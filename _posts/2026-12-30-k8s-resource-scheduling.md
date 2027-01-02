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

위의 예시에서 CPU에 `limits`를 적지 않은 것도 이 차이 때문이다.
CPU는 상한이 없으면 노드에 남는 만큼 더 쓰고, 노드가 붐빌 때는 `requests`가 큰 쪽이 더 많이 나눠 갖는다.
반면 메모리는 상한이 없으면 새는 앱 하나가 노드 전체를 위험하게 만든다.
다만 남는 CPU가 얼마인지에 따라 속도가 달라지면 안 되거나, 여러 팀이 노드를 같이 써서 사용량을 묶어야 한다면 CPU에도 `limits`를 적는다.

### 사용량으로 정하는 requests

값을 정하려면 먼저 실제 사용량을 봐야 한다.
`kubectl top pod`는 지금 이 순간의 값만 보여 주니, 모니터링 도구에 쌓인 기록을 쓴다.
요일마다 부하가 다른 서비스라면 적어도 일주일은 봐야 한다.

일주일을 재서 이런 값이 나왔다고 해 보자(가정한 값이다).

```
CPU      절반의 시간은 120m 이하, 90%의 시간은 210m 이하, 최대 600m
메모리   평소 310Mi, 최대 380Mi
```

CPU는 잠깐 모자라도 느려질 뿐이라 최댓값에 맞출 필요가 없다.
90% 지점인 210m에 여유를 15% 더하면 약 242m이니 `requests`를 250m으로 적는다.
메모리는 모자라면 쫓겨나거나 종료될 수 있으니 최댓값을 기준으로 잡는다.
380Mi에 15%를 더한 437Mi를 올려서 `requests`는 448Mi, `limits`는 그보다 큰 512Mi로 적는다.

CPU `requests`를 500m에서 250m으로 줄이면 차이가 크다.
pod에 내줄 수 있는 CPU가 3.9개인 노드라면 CPU만 따졌을 때 7개 들어가던 pod가 15개까지 들어간다.

이 계산을 자동으로 해 주는 VerticalPodAutoscaler(VPA)도 있다.
VPA도 기본으로 사용량의 90% 지점에 15%를 더해 권장값을 만들고, 메모리는 하루 단위의 최고치를 모아서 계산한다.
쿠버네티스에 기본으로 들어 있지 않아 따로 설치해야 한다.

```yaml
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: web
spec:
  targetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: web
  updatePolicy:
    updateMode: "Off"   # 권장값만 계산하고 pod는 건드리지 않는다
```

처음에는 이렇게 `Off`로 두고 권장값을 내가 적은 값과 비교해 보는 정도가 안전하다.
배포로 앱이 바뀌면 사용량도 바뀌니, 한 번 정한 값도 주기적으로 다시 봐야 한다.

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
목표와 차이가 10% 안쪽이면 그대로 둔다. 평균이 63%라면 63 / 60 = 1.05라서 pod를 늘리지 않는다.

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: web
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: web
  minReplicas: 4
  maxReplicas: 10
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 60   # requests 대비 60%
```

이 사용률은 `requests` 대비 얼마나 쓰는지를 나타낸다.
`requests`를 실제보다 크게 적어 두면 사용률이 낮게 나와서, 앱은 느려지는데 pod는 늘지 않을 수 있다.

늘릴 때와 달리 줄일 때는 기본으로 최근 5분을 보고 천천히 줄인다.
부하가 오르내릴 때마다 pod가 생겼다 없어지는 걸 막기 위해서다.
CPU와 메모리 지표를 쓰려면 Metrics Server도 따로 설치되어 있어야 한다.

지표는 pod를 늘렸을 때 pod 하나당 값이 줄어드는 것으로 골라야 한다.
CPU나 초당 요청 수는 부하를 나눠 가지면 줄어든다.
하지만 캐시처럼 한번 잡은 메모리를 놓지 않는 앱은 pod를 늘려도 메모리 사용률이 그대로라, `maxReplicas`까지 계속 늘어날 수 있다.

### 노드 수의 확장

pod를 늘려도 들어갈 노드가 없으면 `Pending`이 된다.
Cluster Autoscaler나 Karpenter 같은 node autoscaler는 이렇게 자리를 못 찾은 pod를 보고 노드를 추가하고, 노드가 많이 비면 줄인다.
이때도 실제 사용량이 아니라 `requests`를 본다.

노드를 새로 띄우는 데는 pod를 띄우는 것보다 시간이 더 걸린다.
갑자기 몰리는 부하를 받아야 한다면 자동 확장만 믿지 말고 여유분을 미리 두는 것도 고려해야 한다.

## 마무리

노드가 놀고 있어도 pod가 뜨지 못한 건 scheduler가 사용량이 아니라 `requests`를 보기 때문이다.
노드를 고르는 일뿐 아니라 메모리가 부족할 때 누구를 내보낼지, pod와 노드를 언제 늘릴지도 이 값에 영향을 받는다.

이미 돌고 있는 앱이라면 적어 둔 값을 일주일치 사용량과 나란히 놓고 보는 것부터 하면 된다.
메모리 `requests`가 최대 사용량보다 작지 않은지, CPU `requests`가 사용량보다 지나치게 크지 않은지 두 가지를 먼저 본다.

---

# Reference

- [Kubernetes Docs: Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Kubernetes Docs: Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- [Kubernetes Docs: Taints and Tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)
- [Kubernetes Docs: Pod Quality of Service Classes](https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/)
- [Kubernetes Docs: Node-pressure Eviction](https://kubernetes.io/docs/concepts/scheduling-eviction/node-pressure-eviction/)
- [Kubernetes Docs: Horizontal Pod Autoscaling](https://kubernetes.io/docs/concepts/workloads/autoscaling/horizontal-pod-autoscale/)
- [Kubernetes Docs: Vertical Pod Autoscaling](https://kubernetes.io/docs/concepts/workloads/autoscaling/vertical-pod-autoscale/)
- [VPA recommender flags](https://github.com/kubernetes/autoscaler/blob/master/vertical-pod-autoscaler/docs/flags.md)
- [Kubernetes Docs: Node Autoscaling](https://kubernetes.io/docs/concepts/cluster-administration/node-autoscaling/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 2장, 6장, 24장
