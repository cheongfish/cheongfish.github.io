---
title: "[Kubernetes] Label & Namespace"
date: 2026-12-31 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, label, annotation, namespace, resource-quota]
excerpt: "label 하나를 지웠을 때 벌어지는 일에서 시작해, label과 annotation을 고르는 기준, namespace가 나눠 주는 것과 나눠 주지 않는 것까지 정리한 글"
summary:
  - "Service와 ReplicaSet은 pod를 이름이 아니라 label로 찾기 때문에, label을 바꾸면 동작도 바뀐다."
  - "객체를 고르는 데 쓸 값은 label에, 사람이나 도구가 읽기만 할 값은 annotation에 적는다."
  - "namespace는 이름과 정책이 적용되는 범위를 나눈다."
  - "ResourceQuota를 걸면 namespace마다 pod 수와 CPU, 메모리의 총량을 제한할 수 있다."
---

## replicas는 3인데 네 개가 된 pod

`replicas: 3`으로 띄운 nginx pod 중 하나에서 label을 지워 봤다.
이미지도 `replicas`도 건드리지 않았는데 pod가 네 개가 됐다.

```bash
$ kubectl label pod web-79ffc79c64-j8fhw app-
$ kubectl get pod --show-labels
NAME                   READY   STATUS    AGE   LABELS
web-79ffc79c64-j8fhw   1/1     Running   8s    pod-template-hash=79ffc79c64
web-79ffc79c64-lxkh9   1/1     Running   8s    app=web,pod-template-hash=79ffc79c64
web-79ffc79c64-wtjl5   1/1     Running   5s    app=web,pod-template-hash=79ffc79c64
web-79ffc79c64-z5p7v   1/1     Running   8s    app=web,pod-template-hash=79ffc79c64
```

label을 지운 `j8fhw`는 여전히 `Running`이고 `READY`도 `1/1`이지만, Service로 들어온 요청은 더 이상 이 pod로 가지 않는다.
메모처럼 보이는 값 하나를 지웠을 뿐인데 pod 수와 트래픽이 모두 바뀌었다.

namespace도 이름만 보고 짐작했다가는 당황할 수 있다.
dev와 prod를 namespace로 나눠 두었는데도 dev의 pod가 prod의 pod를 그대로 호출하는 경우가 그렇다.

## Label Selector로 연결되는 리소스

label은 객체에 붙이는 key-value 값이다.
pod는 언제든 없어지고 새 이름으로 다시 생기기 때문에, 다른 리소스가 pod의 이름을 적어 두고 관리할 수는 없다.
그래서 이름 대신 "`app=web`이 붙은 pod"처럼 조건을 적어 두는데, 이 조건이 label selector다.

```mermaid
flowchart TB
  S["Service<br/>selector: app=web"] --> A["pod<br/>app=web"]
  S --> B["pod<br/>app=web"]
  R["ReplicaSet<br/>selector: app=web, hash"] --> A
  R --> B
  X["pod<br/>app 없음"]
```

ReplicaSet은 자기 selector에 맞는 pod를 세고, Service는 자기 selector에 맞는 pod로 트래픽을 보낸다.
둘은 서로를 모르고 같은 label을 각자 볼 뿐이다.
`j8fhw`에서 `app`을 지우자 Service는 `j8fhw`를 대상에서 뺐고, ReplicaSet은 pod가 하나 모자란다고 보고 새로 하나를 만들었다.
이때 ReplicaSet은 `j8fhw`를 관리 대상에서 빼기만 하고 지우지는 않아서, 아무도 관리하지 않는 pod로 남았다.

label을 다시 붙이면 이번에는 pod가 네 개라 하나가 남는다.
ReplicaSet은 `j8fhw`를 다시 자기 pod로 받아들이고, 가장 늦게 뜬 `wtjl5`를 지웠다.

이 동작을 일부러 쓰기도 한다.
문제가 생긴 pod의 label을 바꾸면 트래픽에서는 빠지고 자리는 새 pod가 채우니, 남은 pod를 천천히 들여다볼 수 있다.
다 보고 나면 직접 지워야 한다.

반대로 모르고 지웠을 때가 문제다.
객체에는 "이 label을 누가 쓰고 있는지"가 적혀 있지 않아서, Service나 network policy의 selector를 하나씩 찾아봐야 안다.
**label을 추가하는 건 대체로 안전하지만, 지우거나 바꾸기 전에는 그 label을 고르는 selector부터 찾아야 한다.**

## Label과 Annotation의 선택 기준

객체에 key-value를 붙이는 방법은 하나 더 있다.
annotation은 label과 모양이 같지만 selector로 고를 수 없다.
Deployment에 `git-commit=9f2c1ab`을 annotation으로 달고 `kubectl get deploy -l git-commit=9f2c1ab`으로 찾으면 아무것도 나오지 않는다.

대신 값에 제약이 적다.
label의 값은 63자까지고 문자도 영문, 숫자, `-`, `_`, `.`만 쓸 수 있어서, 빌드 URL 하나도 넣지 못한다.

```bash
$ kubectl label deploy web 'note=https://example.com/build/1'
error: invalid label value: "note=https://example.com/build/1": a valid label must be ...
```

같은 URL이 annotation에는 그대로 들어가고, JSON도 넣을 수 있다.

그래서 이 값으로 객체를 골라낼 일이 있는지 보면 된다.
`app`, `env`, `version`처럼 묶어서 조회하거나 연결할 값은 label에 적는다.
커밋 해시, 빌드 주소, 담당자처럼 읽기만 할 값은 annotation이 맞다.
읽는 쪽이 사람이 아닐 때도 많은데, Deployment가 몇 번째 버전인지 적어 두는 `deployment.kubernetes.io/revision`도 annotation이다.

고민된다면 annotation에서 시작하는 편이 낫다고 생각한다.
label은 한번 누가 selector로 쓰기 시작하면 지우기 어려워지기 때문이다.

## Namespace가 나누는 범위

label이 객체를 묶는 방법이라면, namespace는 클러스터 안에 구역을 나누는 방법이다.
가장 먼저 나뉘는 건 이름이다.
같은 namespace 안에서는 같은 종류의 리소스끼리 이름이 겹칠 수 없지만, dev와 prod에는 각각 `web`이라는 Deployment와 Service를 둘 수 있다.
권한(RBAC)과 network policy, 뒤에서 볼 ResourceQuota도 namespace 단위로 건다.

모든 리소스가 namespace에 들어가지는 않는다.
Node와 PersistentVolume, 그리고 namespace 자신은 클러스터 전체에 속한다.
어떤 리소스가 그런지는 `kubectl api-resources --namespaced=false`로 볼 수 있다.

하지만 구역을 나눴다고 네트워크가 막히지는 않는다.
network policy를 하나도 두지 않은 클러스터에서 dev의 pod로 prod를 호출하면 이렇게 나온다.

```bash
$ kubectl -n dev exec deploy/web -- curl -s -o /dev/null -w '%{http_code}\n' http://10.244.0.10
200
$ kubectl -n dev exec deploy/web -- curl -s -o /dev/null -w '%{http_code}\n' http://web.prod
200
```

위는 prod pod의 IP로, 아래는 Service 이름으로 호출한 결과다.
IP를 알아낼 필요도 없이 `web.prod`라는 이름만으로 닿는다.
[Network Model 글](/k8s-network-model/)에서 본 대로 모든 pod는 서로 통신할 수 있는 게 기본이고, namespace는 여기에 아무 제한도 더하지 않는다.
**namespace는 정책을 걸 수 있는 범위를 만들 뿐, 막는 일은 거기에 건 정책이 한다.**

트래픽을 막으려면 [network policy](/k8s-network-policy/)를 같이 둬야 하고, 이것도 정책을 지원하는 네트워크 플러그인이 있어야 동작한다.
그렇게 해도 노드와 control plane은 여전히 함께 쓴다.
운영 환경을 확실히 떼어 놓아야 한다면 클러스터를 따로 두는 방법까지 비교해야 한다.

## ResourceQuota를 이용한 자원 제한

namespace를 나눠도 노드는 함께 쓰기 때문에, dev에서 pod를 많이 띄우면 prod가 쓸 자리가 줄어든다.
ResourceQuota는 namespace 하나가 가져갈 수 있는 총량을 정한다.

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: dev-quota
  namespace: dev
spec:
  hard:
    pods: "10"
    requests.cpu: "2"
    requests.memory: 4Gi
```

pod는 10개까지, `requests`의 합은 CPU 2개와 메모리 4Gi까지다.
그런데 이 quota를 건 namespace에 평소처럼 Deployment를 만들면 pod가 하나도 뜨지 않는다.

```
NAME                  READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/web   0/2     0            0           4s
```

`Pending`인 pod조차 없어서 `kubectl get pod`만 봐서는 이유를 알 수 없다.
pod를 만들려다 거절당한 건 ReplicaSet이라, 이유는 ReplicaSet의 이벤트에 남는다.

```
Error creating: pods "web-79ffc79c64-bxckn" is forbidden: failed quota: dev-quota:
must specify requests.cpu for: nginx; requests.memory for: nginx
```

총량을 계산하려면 pod마다 얼마를 쓸지 알아야 하는데, `requests`를 적지 않아서 거절한 것이다.
quota로 제한한 항목은 pod에도 적어야 하고, `requests`를 넣자 바로 두 개가 떴다.
매번 적기 번거롭다면 LimitRange로 namespace의 기본값을 정해 둘 수 있다.

`requests` 기준이니 실제 사용량을 제한하는 건 아니다.
예약한 양과 실제로 쓰는 양의 차이는 [Resource & Scheduling 글](/k8s-resource-scheduling/)에서 다뤘다.

## 마무리

pod가 네 개가 된 건 label이 빠진 pod를 ReplicaSet이 더 이상 자기 것으로 세지 않았기 때문이다.
dev에서 prod를 호출할 수 있었던 건 통신을 막는 일이 원래 namespace의 몫이 아니어서다.
label도 namespace도 selector나 정책이 가리킬 대상을 정해 줄 뿐, 그 자체로 무언가를 지켜 주지는 않는다.

label을 지우거나 namespace로 환경을 나누기 전에는 이런 걸 확인해 보면 된다.

- 이 label을 selector로 쓰는 Service, workload, network policy가 있나?
- 다른 namespace에서 이 Service를 호출해도 괜찮은가?
- 한 namespace가 노드의 자리를 다 차지하면 누가 막아 주나?

---

# Reference

- [Kubernetes Docs: Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- [Kubernetes Docs: Annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/)
- [Kubernetes Docs: Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)
- [Kubernetes Docs: ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- [Kubernetes Docs: Resource Quotas](https://kubernetes.io/docs/concepts/policy/resource-quotas/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 1장
