---
title: "[Kubernetes] Workload"
date: 2026-12-30 21:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, deployment, statefulset, job, daemonset]
excerpt: "Deployment, StatefulSet, Job, DaemonSet이 pod를 어떻게 다르게 관리하는지, 앱의 성격에 따라 무엇을 고르면 되는지 정리한 글"
summary:
  - "pod를 직접 만들지 않고 Deployment 같은 workload 리소스에 맡기면, 정해 둔 pod 수를 컨트롤러가 유지한다."
  - "Deployment는 ReplicaSet을 새로 만들어 조금씩 교체하기 때문에, 새 버전이 뜨지 못해도 기존 pod가 남는다."
  - "StatefulSet은 pod마다 고정된 이름과 저장소를 주고, pod가 없어져도 저장소는 지우지 않는다."
  - "끝이 있는 작업은 Job과 CronJob으로, 노드마다 하나씩 필요한 에이전트는 DaemonSet으로 띄운다."
---

## 잘못된 이미지로 배포해도 멈추지 않은 서비스

존재하지 않는 이미지 태그로 배포를 해도 서비스가 멈추지 않을 때가 있다.
pod 3개로 돌던 nginx의 이미지를 없는 태그로 바꾸면 이렇게 된다.

```
NAME                   READY   STATUS         RESTARTS   AGE
web-6df6f6b856-mnfpw   0/1     ErrImagePull   0          8s
web-79ffc79c64-6nlhk   1/1     Running        0          30s
web-79ffc79c64-nf8cn   1/1     Running        0          30s
web-79ffc79c64-rxt8h   1/1     Running        0          30s
```

새 pod는 이미지를 받지 못해 실패했지만 기존 pod 3개는 그대로 남아 있다.
pod를 직접 만들었다면 기존 pod를 언제 내릴지까지 사람이 챙겨야 했을 텐데, 여기서는 Deployment가 대신했다.

하지만 Deployment에 맡긴다고 늘 이렇게 지켜지는 건 아니다.
앱이 뜨기는 하는데 요청을 처리하지 못하는 상태라면 기존 pod가 내려가 버릴 수 있다.
DB처럼 pod마다 가진 데이터가 다르면 아무 pod나 하나 더 띄우는 것으로는 부족하다.

## Workload 리소스의 역할

pod는 언제든 없어질 수 있고, 직접 만든 pod는 없어져도 아무도 다시 만들어 주지 않는다.
그래서 보통은 pod를 직접 만들지 않고, 어떤 pod가 몇 개 있어야 하는지를 workload 리소스에 적어 둔다.
그러면 컨트롤러가 그 수를 유지한다.

리소스가 여러 종류인 건 앱마다 "유지한다"의 뜻이 다르기 때문이다.
웹 서버는 어느 pod가 요청을 받든 상관없지만, DB는 어느 pod가 어떤 데이터를 갖고 있는지가 중요하다.
배치 작업은 계속 떠 있는 게 아니라 끝나야 정상이다.

| 앱의 성격 | 리소스 | 유지하는 상태 |
|---|---|---|
| 서로 바꿔도 되는 서버 | Deployment | 똑같은 pod N개 |
| 각자 데이터를 가진 서버 | StatefulSet | 이름과 저장소가 고정된 pod N개 |
| 끝이 있는 작업 | Job, CronJob | 정해진 횟수의 성공 |
| 노드마다 필요한 에이전트 | DaemonSet | 노드마다 pod 1개 |

## Deployment를 이용한 무중단 배포

Deployment는 pod를 직접 관리하지 않고 ReplicaSet을 거친다.
ReplicaSet은 정해진 수의 pod를 유지하는 일만 하고, Deployment는 버전마다 ReplicaSet을 하나씩 만들어서 교체를 관리한다.

```mermaid
flowchart LR
  D["Deployment web"] --> R1["ReplicaSet 이전 버전<br/>3 → 0"]
  D --> R2["ReplicaSet 새 버전<br/>0 → 3"]
  R1 --> P1["기존 pod"]
  R2 --> P2["새 pod"]
```

기본 전략인 RollingUpdate는 새 pod를 띄우고 준비가 되면 기존 pod를 줄이는 식으로 조금씩 바꾼다.
한 번에 얼마나 더 띄우고(`maxSurge`) 얼마나 모자라도 되는지(`maxUnavailable`)는 둘 다 기본값이 25%다.
pod가 3개면 `maxUnavailable`은 내림해서 0개, `maxSurge`는 올림해서 1개가 된다.
그래서 처음 예시에서는 새 pod 하나가 준비될 때까지 기존 pod를 하나도 줄이지 않았다.
pod가 4개 이상이면 `maxUnavailable`도 1개 이상이 되니, 새 pod가 준비되기 전에 일부가 먼저 내려갈 수 있다.

이전 ReplicaSet은 pod 수를 0개로 줄인 채 기본 10개까지 남겨 두기 때문에 되돌리는 것도 간단하다.

```bash
$ kubectl rollout undo deployment/web
$ kubectl get rs
NAME             DESIRED   CURRENT   READY   AGE
web-6df6f6b856   0         0         0       8s
web-79ffc79c64   3         3         3       30s
```

다만 이 보호는 새 pod가 준비됐는지를 제대로 판단할 때만 통한다.
이미지가 없으면 바로 드러나지만, 앱이 뜨기는 하는데 요청을 처리하지 못하는 상태라면 readiness probe가 있어야 걸러진다.
**readiness probe가 없으면 컨테이너가 뜨기만 해도 준비된 것으로 보고 기존 pod를 줄인다.**

교체하는 동안에는 두 버전이 같이 요청을 받으니, DB 스키마나 API가 두 버전에서 모두 동작해야 한다.
같이 떠 있으면 안 되는 앱이라면 기존 pod를 모두 내린 뒤 새로 띄우는 Recreate 전략을 쓰는데, 그 사이에는 서비스가 중단된다.

## StatefulSet과 Volume을 이용한 상태 유지

DB처럼 pod마다 가진 데이터가 다르면, 다시 뜬 pod가 원래 이름과 저장소를 되찾아야 한다.

### 고정된 이름

Deployment의 pod는 지우면 이름이 다른 pod가 새로 생긴다.
반면 StatefulSet의 pod는 `db-0`, `db-1`처럼 번호가 붙고, 지워져도 같은 이름으로 돌아온다.
두 리소스의 pod를 하나씩 지우고 4초 뒤에 보면 `db-0`은 이름이 그대로고 web은 새 이름으로 바뀌어 있다(지우지 않은 web pod 2개는 뺐다).

```
db-0                   1/1   Running   0     4s
db-1                   1/1   Running   0     29s
web-79ffc79c64-bhwhg   1/1   Running   0     4s
```

이름이 고정되니 headless Service(Cluster IP 없이 pod의 주소를 바로 알려 주는 Service)와 함께 쓰면 pod마다 DNS 이름도 고정된다.
primary와 replica처럼 특정 pod를 골라서 연결해야 하는 DB에 필요한 성질이다.
기본 설정에서는 번호 순서대로 하나씩 띄우고, 줄일 때는 뒤 번호부터 내린다.

### PVC와 저장소

컨테이너 안에 쓴 파일은 컨테이너가 다시 만들어지면 없어지기 때문에, 남겨야 하는 데이터는 볼륨에 둔다.
쿠버네티스는 저장소를 쓰는 쪽과 제공하는 쪽을 나눠 놓았다.

- PersistentVolumeClaim(PVC): 앱이 "100Mi짜리 저장소가 필요하다"고 적는 요청
- PersistentVolume(PV): 그 요청에 연결되는 실제 저장소
- StorageClass: 요청이 들어왔을 때 어떤 저장소를 자동으로 만들지 정한 것

앱은 PVC만 적으면 되고, 그 뒤가 클라우드 디스크인지 다른 저장소인지는 몰라도 된다.
StatefulSet은 pod마다 PVC를 따로 만들어서, `db-0`이 다시 만들어져도 원래 쓰던 저장소에 다시 연결해 준다.
시작할 때마다 볼륨에 한 줄씩 남기게 하고 `db-0`을 지워 보면, 새로 뜬 pod에서 이전 기록까지 두 줄이 보인다.

pod 수를 2개에서 1개로 줄여도 `db-1`의 PVC는 남는다.
데이터를 실수로 지우지 않게 하려는 동작인데, 반대로 말하면 필요 없어진 저장소는 직접 지워야 비용이 나가지 않는다.

**StatefulSet이 해 주는 건 이름과 저장소를 지키는 데까지고, 복제나 장애 시 primary 전환은 DB가 하거나 별도 도구가 맡는다.**

## Job, CronJob, DaemonSet

Job은 pod가 성공적으로 끝날 때까지 책임진다.
실패하면 `backoffLimit`까지 다시 시도하고, 성공하면 더 띄우지 않는다.
CronJob은 정해진 시간마다 Job을 만든다.

배치 작업은 같은 일이 두 번 실행돼도 괜찮게 만들어 두는 편이 안전하다.
Job은 재시도하면서 중간까지 한 일을 다시 할 수 있고, CronJob은 기본 설정에서 앞의 작업이 안 끝났어도 다음 작업을 시작한다.
겹치면 안 된다면 `concurrencyPolicy`를 `Forbid`로 바꾼다.

DaemonSet은 노드마다 pod를 하나씩 띄운다.
로그 수집기나 모니터링 에이전트처럼 노드 자체를 지켜봐야 하는 프로그램이 대상이고, 노드가 추가되면 거기에도 자동으로 뜬다.
`kube-proxy`도 보통 이 방식으로 돈다.

## 마무리

잘못된 이미지로 배포해도 서비스가 살아 있었던 건 Deployment가 새 pod가 준비되기 전에는 기존 pod를 줄이지 않았기 때문이다.
어떤 리소스를 쓸지는 pod가 없어졌을 때 무엇이 돌아와야 하는지로 고르면 된다.
아무 pod나 하나 더 뜨면 되면 Deployment, 같은 이름과 데이터가 돌아와야 하면 StatefulSet, 한 번 성공하고 끝나면 되는 작업은 Job, 노드마다 있어야 하면 DaemonSet이다.

다만 DB를 StatefulSet으로 띄울 수 있다는 것과 직접 운영하는 게 낫다는 건 다른 문제다.
백업과 복제, 장애 전환까지 맡을 준비가 안 됐다면 관리형 DB를 쓰는 선택지도 같이 놓고 비교해야 한다.

---

# Reference

- [Kubernetes Docs: Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Kubernetes Docs: StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [Kubernetes Docs: Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Kubernetes Docs: Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [Kubernetes Docs: CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- [Kubernetes Docs: DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 3장, 7장, 8장, 9장, 11장
