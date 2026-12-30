---
title: "[Kubernetes] Resource & Scheduling"
date: 2026-12-30 22:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, scheduling, qos, hpa]
excerpt: "노드가 놀고 있는데 pod가 Pending에 머무는 이유부터 requests와 limits, 노드 선택, 축출, 오토스케일링까지 정리한 글"
summary:
  - "scheduler는 실제 사용량이 아니라 `requests`의 합을 보고 노드를 고른다."
  - "CPU는 `limits`를 넘으면 느려지고, 메모리는 넘으면 컨테이너가 종료될 수 있다."
  - "노드 메모리가 부족하면 `requests`보다 많이 쓰는 pod가 먼저 쫓겨난다."
  - "HPA는 pod 수를, node autoscaler는 노드 수를 조절하고, `requests`를 잘못 적으면 둘 다 제때 늘지 않을 수 있다."
---

## 비어 있는 노드와 Pending에 머문 pod

노드의 CPU가 거의 놀고 있는데도 pod가 뜨지 못할 때가 있다.
CPU가 12개인 worker 노드 2대에, 아무 일도 하지 않는 pod 3개를 띄운 결과다.

```
idle-748884bfcf-7j2h9   1/1   Running   blog-wl-worker
idle-748884bfcf-hv8xz   1/1   Running   blog-wl-worker2
idle-748884bfcf-vqkt5   0/1   Pending   <none>
```

세 번째 pod의 이벤트에는 `2 Insufficient cpu`라고 적혀 있다.
pod는 `sleep`만 하고 있으니 CPU가 실제로 모자란 건 아니다.
pod마다 CPU를 7.2개씩 쓰겠다고 적어 둔 게 이유다.

이렇게 적어 둔 값은 pod를 띄울 때만 쓰이지 않는다.
메모리를 실제보다 작게 적으면 노드의 메모리가 부족할 때 먼저 쫓겨날 수 있고, CPU를 크게 적으면 앱이 느려지는데도 pod가 늘지 않을 수 있다.

## Requests와 Limits

컨테이너에는 자원에 대해 두 가지 값을 적을 수 있다.

```yaml
resources:
  requests:
    cpu: 500m        # CPU 0.5개
    memory: 256Mi
  limits:
    memory: 512Mi
```

`requests`는 이만큼은 필요하다는 예약이고, `limits`는 이 이상은 쓰지 말라는 상한이다.
scheduler는 `requests`만 본다.
노드에 이미 배정된 pod들의 `requests`를 더해서 남은 자리가 있는지 계산하고, 실제로 얼마나 쓰는지는 따지지 않는다.
그래서 12개짜리 노드에 7.2개를 예약한 pod가 하나 뜨면, 그 pod가 놀고 있어도 두 번째 pod는 들어갈 수 없다.

**`requests`를 크게 잡으면 노드가 비어 있는데도 자리가 없고, 작게 잡으면 한 노드에 너무 많이 몰린다.**

`limits`를 넘었을 때는 자원에 따라 결과가 다르다.
CPU는 나눠 쓸 수 있는 자원이라 상한에 닿으면 느려질 뿐이지만, 메모리는 이미 쓴 것을 뺏을 수 없어서 컨테이너가 종료될 수 있다.
상한이 50Mi인 컨테이너에서 메모리를 계속 쓰면 상태가 `OOMKilled`로 바뀌고 종료 코드 137이 남는다.
앱 로그에 아무것도 없이 재시작이 반복된다면 이 상태부터 확인해 볼 만하다.

## 노드 선택 과정

scheduler는 두 단계로 노드를 고른다.
먼저 조건에 맞지 않는 노드를 걸러 내고(filtering), 남은 노드에 점수를 매겨(scoring) 가장 높은 곳을 고른다.

```mermaid
flowchart LR
  A["모든 노드"] --> B["Filtering<br/>requests, taint, affinity"]
  B --> C["Scoring<br/>남은 노드에 점수"]
  C --> D["노드 배정"]
  B -- "남은 노드 없음" --> E["Pending"]
```

자원 말고도 노드를 거르는 조건이 있다.

- nodeSelector, node affinity: pod가 원하는 노드를 고른다. GPU가 있는 노드에만 띄우고 싶을 때 쓴다.
- taint와 toleration: 노드가 pod를 밀어낸다. taint가 걸린 노드에는 그걸 견디겠다고(toleration) 적은 pod만 뜰 수 있다.
- pod affinity, anti-affinity: 다른 pod의 위치를 보고 정한다. 같은 앱의 pod를 서로 다른 노드에 흩어 놓을 때 쓴다.

toleration은 그 노드에 떠도 된다는 허락일 뿐, 거기에 뜨게 만드는 설정은 아니다.
특정 노드를 어떤 팀의 전용으로 쓰려면 taint로 다른 pod를 막고, node affinity로 그 팀의 pod를 끌어와야 한다.

조건에 맞는 노드가 없으면 pod는 `Pending`에 머문다.
이유는 `kubectl describe pod`의 이벤트에 노드별로 나온다.
처음 예시에서는 worker 2대가 CPU 부족으로, control plane 노드 1대는 taint 때문에 빠졌다.

```
0/3 nodes are available: 1 node(s) had untolerated taint
{node-role.kubernetes.io/control-plane: }, 2 Insufficient cpu.
```

## 자원 부족 시의 축출 순서

`requests`보다 많이 쓰는 pod가 여럿이면 노드의 메모리가 실제로 모자랄 수 있다.
이때 kubelet은 노드 전체가 멈추는 걸 막으려고 pod를 골라 내보낸다(eviction, 축출).

쿠버네티스는 `requests`와 `limits`를 어떻게 적었는지에 따라 pod에 QoS class를 붙인다.

| QoS class | 조건 | 메모리 부족 시 |
|---|---|---|
| BestEffort | 아무것도 적지 않음 | 가장 먼저 쫓겨나기 쉽다 |
| Burstable | 일부만 적거나 두 값이 다름 | `requests`를 넘게 쓰면 먼저 대상이 된다 |
| Guaranteed | 모든 컨테이너의 CPU와 메모리에서 두 값이 같음 | 가장 나중 |

다만 kubelet이 QoS class를 직접 보고 순서를 정하지는 않는다.
실제 사용량이 `requests`를 넘었는지를 먼저 보고, 그다음 pod의 우선순위(priority)와 얼마나 넘었는지를 본다.
BestEffort는 `requests`가 없어서 조금만 써도 넘은 셈이 되니 결과적으로 먼저 나가는 것이다.

**그래서 중요한 앱일수록 메모리 `requests`를 실제 사용량에 맞게 적어 둬야 쫓겨날 가능성이 줄어든다.**

## 부하에 따른 자동 확장

부하가 늘면 pod를 늘리면 되지만, 늘어난 pod가 들어갈 자리가 없으면 노드도 늘려야 한다.

### Pod 수의 확장

HorizontalPodAutoscaler(HPA)는 CPU 사용률 같은 지표를 보고 pod 수를 조절한다.
기본으로 15초마다 확인하고, 필요한 수는 이렇게 계산한다.

```
필요한 pod 수 = 올림(현재 pod 수 × 현재 값 / 목표 값)
```

pod 4개가 평균 90%를 쓰고 있고 목표가 60%라면 4 × 90 / 60 = 6개가 된다.
이 사용률은 `requests` 대비 얼마나 쓰는지를 나타낸다.
`requests`를 실제보다 크게 적어 두면 사용률이 낮게 나와서, 앱은 느려지는데 pod는 늘지 않을 수 있다.

늘릴 때와 달리 줄일 때는 기본으로 최근 5분을 보고 천천히 줄인다.
부하가 오르내릴 때마다 pod가 생겼다 없어지는 걸 막기 위해서다.
CPU와 메모리 지표를 쓰려면 Metrics Server도 따로 설치되어 있어야 한다.

### 노드 수의 확장

pod를 늘려도 들어갈 노드가 없으면 `Pending`이 된다.
Cluster Autoscaler나 Karpenter 같은 node autoscaler는 이렇게 자리를 못 찾은 pod를 보고 노드를 추가하고, 노드가 많이 비면 줄인다.
이때도 실제 사용량이 아니라 `requests`를 본다.

노드를 새로 띄우는 데는 pod를 띄우는 것보다 시간이 더 걸린다.
갑자기 몰리는 부하를 받아야 한다면 자동 확장만 믿지 말고 여유분을 미리 두는 것도 고려해야 한다.

## 마무리

노드가 놀고 있어도 pod가 뜨지 못한 건 scheduler가 사용량이 아니라 `requests`를 보기 때문이다.
노드를 고르는 일뿐 아니라 메모리가 부족할 때 누구를 내보낼지, pod와 노드를 언제 늘릴지도 이 값에 영향을 받는다.

처음부터 정확한 값을 알기는 어려우니, 일단 적어 두고 실제 사용량을 보면서 맞춰 가면 된다.
메모리 `requests`가 평소 사용량보다 작지 않은지, CPU `requests`가 사용량보다 지나치게 크지 않은지 두 가지부터 보면 된다.

---

# Reference

- [Kubernetes Docs: Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Kubernetes Docs: Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- [Kubernetes Docs: Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- [Kubernetes Docs: Pod Quality of Service Classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/)
- [Kubernetes Docs: Node-pressure Eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)
- [Kubernetes Docs: Horizontal Pod Autoscaling](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/)
- [Kubernetes Docs: Node Autoscaling](https://kubernetes.io/docs/concepts/cluster-administration/node-autoscaling/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 2장, 6장, 24장
