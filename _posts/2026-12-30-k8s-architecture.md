---
title: "[Kubernetes] Architecture"
date: 2026-12-30 19:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, control-plane, kubelet, etcd]
excerpt: "kubectl apply 한 번에 쿠버네티스 구성 요소들이 어떤 순서로 움직이는지, 멈추면 무엇이 안 되는지 정리한 글"
summary:
  - "클러스터는 상태를 저장하고 판단하는 control plane과 pod를 실제로 실행하는 노드로 나뉜다."
  - "사용자는 원하는 상태(spec)를 API server에 기록하고, 컨트롤러가 현재 상태를 거기에 맞춘다."
  - "Deployment를 만들면 deployment controller, replicaset controller, scheduler, kubelet이 차례로 이어받는다."
  - "control plane이 멈춰도 이미 떠 있는 pod는 계속 돌지만, 새로 만들거나 옮기는 일은 되지 않는다."
---

## API server가 멈춰도 응답하는 서비스

쿠버네티스에서는 컨테이너를 pod라는 단위로 묶어서 띄우고, 어떤 pod를 몇 개 띄울지는 Deployment에 적는다.
Deployment를 하나 만들면 명령은 바로 끝나지만, 이때 pod는 아직 뜨지 않았다.

```bash
$ kubectl apply -f web.yaml
deployment.apps/web created
```

`created`는 Deployment라는 객체가 저장됐다는 뜻이다.
그 뒤에 컨테이너를 실제로 띄우는 일은 여러 구성 요소가 나눠서 한다.

일을 나눠 맡기 때문에 하나가 멈췄을 때 나타나는 증상도 제각각이다.
모든 요청이 거쳐 가는 API server가 멈췄는데 서비스는 계속 응답하기도 하고, pod가 3개뿐인데 `kubectl`에는 `4/4`로 나오기도 한다.

## 클러스터의 구성 요소

쿠버네티스 클러스터는 control plane과 하나 이상의 노드로 이루어진다.
control plane은 클러스터의 상태를 저장하면서 무엇을 해야 할지 정하고, 노드는 그 결정에 따라 pod를 실행한다.

```mermaid
flowchart TB
  U["kubectl"] --> API
  subgraph CP["Control Plane"]
    API["kube-apiserver"]
    ETCD[("etcd")]
    SCH["kube-scheduler"]
    CM["kube-controller-manager"]
    API <--> ETCD
    SCH <--> API
    CM <--> API
  end
  subgraph N["Node"]
    KP["kube-proxy"]
    KL["kubelet"]
    CR["container runtime"]
    P["Pod"]
    KL --> CR --> P
  end
  API <--> KP
  API <--> KL
```

### Control Plane

- `kube-apiserver`: 쿠버네티스 API를 제공하는 입구다. `kubectl`도, 다른 구성 요소도 모두 여기로 요청을 보낸다.
- `etcd`: 클러스터의 모든 데이터를 저장하는 key-value 저장소다.
- `kube-scheduler`: 아직 노드가 정해지지 않은 pod를 찾아서 어느 노드에 띄울지 고른다.
- `kube-controller-manager`: Deployment, Job, Node처럼 대상별로 나뉜 컨트롤러들을 한 프로세스로 묶어서 실행한다.

클라우드에서 쓴다면 load balancer 같은 클라우드 자원을 다루는 `cloud-controller-manager`가 하나 더 붙는다.

### Node

- `kubelet`: 노드마다 도는 에이전트로, 자기 노드에 배정된 pod의 컨테이너가 잘 돌고 있는지 챙긴다.
- `container runtime`: 컨테이너를 실제로 실행한다. containerd나 CRI-O가 여기에 해당한다.
- `kube-proxy`: Service로 들어온 연결이 pod까지 가도록 노드의 네트워크 규칙을 관리한다. eBPF 글에서 다루는 것처럼 네트워크 플러그인이 이 역할을 대신하면 없어도 된다.

그림에서 화살표는 거의 다 API server로 모인다.
scheduler가 kubelet에게 직접 pod를 띄우라고 말하지 않고, 컨트롤러가 scheduler를 부르지도 않는다.
**컨트롤러와 scheduler, kubelet은 서로에게 일을 시키지 않고, API server에 기록된 상태를 보고 각자 움직인다.**

## Desired State와 Control Loop

이렇게 움직일 수 있는 건 사용자가 원하는 상태를 적어 두기 때문이다.
쿠버네티스 객체는 대부분 `spec`과 `status`를 갖는데, `spec`에는 사용자가 원하는 상태(desired state)를 적고, `status`에는 쿠버네티스가 확인한 현재 상태(current state)를 적는다.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 3          # pod가 3개 있어야 한다
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: nginx
          image: nginx:1.28
```

여기에는 "pod를 3개 만들어라"가 아니라 "pod가 3개 있어야 한다"가 적혀 있다.
컨트롤러는 자기가 맡은 객체를 지켜보다가 `spec`과 현재 상태가 다르면 그 차이를 줄이는 작업을 하고, 이 과정을 계속 반복한다.
공식 문서는 이걸 온도 조절기에 비유한다.
원하는 온도를 맞춰 두면 조절기가 방의 온도를 보면서 알아서 난방을 켜고 끄는 것과 같다.

그래서 처음 만들 때와 장애가 났을 때의 동작이 다르지 않다.
pod 3개 중 하나를 지우면 컨트롤러가 보기에는 하나가 모자란 상태일 뿐이라, 처음에 그랬던 것처럼 하나를 더 만든다.

## Deployment 생성 이후의 처리 과정

위의 `web.yaml`을 적용한 뒤 `kubectl get events`로 이벤트를 보면 누가 무슨 일을 했는지 남아 있다.
pod 하나에 해당하는 것만 추려 처리되는 순서로 놓으면 이렇다.

```
FROM                    REASON              MESSAGE
deployment-controller   ScalingReplicaSet   Scaled up replica set web-fbdc6fc8c from 0 to 3
replicaset-controller   SuccessfulCreate    Created pod: web-fbdc6fc8c-p2rb9
default-scheduler       Scheduled           Successfully assigned default/web-fbdc6fc8c-p2rb9 to ...
kubelet                 Pulling             Pulling image "nginx:1.28"
kubelet                 Created             Created container: nginx
kubelet                 Started             Started container nginx
```

1. `kubectl`이 API server에 Deployment를 보내면, API server는 인증과 권한, 내용을 검사한 뒤 etcd에 저장한다. 명령은 여기서 끝난다.
2. deployment controller가 새 Deployment를 보고 ReplicaSet을 만든다.
3. replicaset controller가 ReplicaSet을 보고 pod 객체 3개를 만든다. 이때 pod는 API server에 기록만 됐을 뿐 어느 노드에 뜰지 정해지지 않았다.
4. scheduler가 아직 노드가 정해지지 않은 pod를 보고, 조건에 맞는 노드를 추린 뒤 점수가 가장 높은 곳을 골라 기록한다.
5. 그 노드의 kubelet이 자기에게 배정된 pod를 보고 container runtime으로 이미지를 받아 컨테이너를 실행한다. 그리고 결과를 다시 API server에 보고한다.

단계마다 하는 일은 API server에서 바뀐 것을 보고, 자기 몫을 처리해서, 결과를 다시 API server에 적는 것이다.
이때 매번 전체를 다시 조회하지는 않고, watch라는 방식으로 바뀐 내용만 이어서 받는다.

## 구성 요소별 장애의 영향

역할이 이렇게 나뉘어 있으면 하나가 멈췄을 때 안 되는 일도 다르다.
kind로 만든 v1.34 클러스터에서 구성 요소를 멈춰 보면 이런 차이가 나온다.
kube-apiserver는 kube-controller-manager도 멈춘 상태에서 확인했다.

| 멈춘 구성 요소 | 시도한 작업 | 결과 |
|---|---|---|
| kube-scheduler | replica를 3개에서 4개로 늘림 | 새 pod가 만들어지지만 노드가 정해지지 않아 `Pending`에 머문다 |
| kube-controller-manager | pod 4개 중 하나를 삭제 | 3개로 줄어든 채 다시 만들어지지 않는다 |
| kube-apiserver | pod에 HTTP 요청, 컨테이너 종료 | `kubectl`은 실패하지만 nginx는 계속 응답하고, 종료된 컨테이너도 kubelet이 다시 띄운다 |

kube-controller-manager를 멈추면 표시되는 숫자도 믿을 수 없다.
pod는 3개뿐인데 `kubectl get deploy`에는 계속 `4/4`로 나온다.
이 숫자도 컨트롤러가 `status`에 적어 주는 값이라, 적을 컨트롤러가 없으면 마지막 값이 그대로 남는다.

API server가 멈춰도 서비스가 바로 끊기지 않는 건 컨테이너를 실행하고 지키는 일을 노드의 kubelet이 맡고 있기 때문이다.
**control plane 장애는 돌고 있는 pod를 바로 멈추지 않지만, 클러스터가 변화에 대응하지 못하게 만든다.**

반대로 노드가 통째로 응답하지 않으면 control plane이 대응한다.
node controller가 그 노드의 `Ready` 상태를 `Unknown`으로 바꾸고, 기본값으로 5분을 기다린 뒤 거기 있던 pod를 내보내기 시작한다.
노드 하나가 죽었는데 pod가 바로 옮겨지지 않는다면 이 대기 시간 때문일 수 있다.

## 마무리

`kubectl apply`는 원하는 상태를 API server에 기록하는 데까지고, pod를 띄우는 일은 컨트롤러와 scheduler, kubelet이 그 기록을 보고 이어서 한다.
그래서 pod가 뜨지 않을 때는 어디까지 진행됐는지를 보면 원인을 좁힐 수 있다.

- pod 객체가 아예 없나? ReplicaSet을 거쳐 pod를 만드는 컨트롤러 쪽을 본다.
- pod가 있는데 배정된 노드가 없나? scheduler가 고를 수 있는 노드가 있는지 본다.
- 노드까지 정해졌는데 실행되지 않나? 그 노드의 kubelet과 이미지, 컨테이너를 본다.

---

# Reference

- [Kubernetes Docs: Cluster Architecture](https://kubernetes.io/docs/concepts/architecture/)
- [Kubernetes Docs: Controllers](https://kubernetes.io/docs/concepts/architecture/controller/)
- [Kubernetes Docs: Objects In Kubernetes](https://kubernetes.io/docs/concepts/overview/working-with-objects/)
- [Kubernetes Docs: Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)
- [Kubernetes Docs: Nodes](https://kubernetes.io/docs/concepts/architecture/nodes/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 22장
