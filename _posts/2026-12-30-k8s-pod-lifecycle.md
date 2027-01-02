---
title: "[Kubernetes] Pod Lifecycle"
date: 2026-12-30 20:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, pod, probe, configmap]
excerpt: "pod가 만들어져서 종료될 때까지 설정 주입, probe, SIGTERM이 각각 어느 시점에 필요한지 따라가 본 글"
summary:
  - "pod는 IP와 볼륨을 함께 쓰는 컨테이너 묶음이고, 쿠버네티스가 배포하는 가장 작은 단위다."
  - "앱 컨테이너는 init container가 모두 끝난 뒤에 시작하고, 설정은 ConfigMap과 Secret으로 밖에서 넣는다."
  - "liveness probe가 실패하면 컨테이너를 재시작하고, readiness probe가 실패하면 재시작 없이 트래픽만 끊는다."
  - "종료할 때는 SIGTERM을 먼저 보내고 기본 30초를 기다린 뒤 SIGKILL로 끝낸다."
---

## Running인데 요청을 받지 못하는 pod

`kubectl get pod`에 `Running`이라고 나오는데 요청은 받지 못하는 pod가 있다.

```
NAME   READY   STATUS    RESTARTS   AGE
web    0/1     Running   0          30s
```

`Running`은 컨테이너가 떠 있다는 말이지 앱이 일할 준비가 됐다는 말은 아니다.
둘이 왜 다른지는 pod가 만들어져서 종료될 때까지 어떤 단계를 거치는지 보면 알 수 있다.

종료할 때도 겉으로 보이는 것과 실제가 다를 때가 있다.
앱에 종료 코드를 넣었는데도 pod를 지울 때마다 30초를 꽉 채우거나, 종료는 잘 되는데 그사이에 들어온 요청 일부가 실패하는 경우다.

## 컨테이너 묶음으로서의 Pod

쿠버네티스는 컨테이너를 하나씩 띄우지 않고 pod로 묶어서 띄운다.
pod는 배포하는 가장 작은 단위로, 안에 있는 컨테이너들은 항상 같은 노드에 함께 뜨고 IP를 같이 쓴다.
그래서 서로 `localhost`로 통신할 수 있고, 볼륨을 같이 연결하면 파일도 주고받을 수 있다.

하지만 웹 서버와 DB를 한 pod에 넣으면 웹 서버만 늘리고 싶어도 DB까지 같이 늘어난다.
대부분은 pod 하나에 앱 컨테이너 하나를 두고, 로그 수집기처럼 앱 옆에 꼭 붙어 있어야 하는 것만 같이 넣는다.

pod는 고쳐 쓰기보다 새로 만드는 쪽에 가깝다.
컨테이너가 죽으면 같은 pod 안에서 다시 띄우지만, 노드가 죽으면 그 pod가 다른 노드로 옮겨 가지 않고 비슷한 pod가 새로 만들어진다.
**pod는 언제든 종료되고 새로 만들어질 수 있어서, 앱도 시작과 종료를 자주 겪는다고 보고 준비해야 한다.**

```mermaid
flowchart LR
  A["Pending<br/>node 배정, 이미지 다운로드"] --> B["Init container<br/>차례로 실행"]
  B --> C["Running<br/>probe로 상태 확인"]
  C --> D["Terminating<br/>SIGTERM 후 정리"]
```

## 시작 단계의 초기화와 설정 주입

앱이 뜨지 않거나 바꾼 설정이 반영되지 않을 때는 앱보다 이 단계를 먼저 본다.

### Init Container

앱보다 먼저 끝나야 하는 일은 init container에 맡긴다.
설정 파일을 받아 오거나 DB가 뜰 때까지 기다리는 일이 여기에 해당한다.
여러 개를 적으면 하나씩 차례로 실행하고, 모두 성공해야 앱 컨테이너가 시작된다.
다만 `restartPolicy: Always`를 붙인 init container는 사이드카로 취급되어, 끝나기를 기다리지 않고 앱 옆에서 계속 실행된다.

init container를 하나 넣고 상태를 지켜보면 순서가 그대로 보인다.

```bash
$ kubectl get pod web -w
NAME   READY   STATUS            RESTARTS   AGE
web    0/1     Init:0/1          0          0s
web    0/1     PodInitializing   0          10s
web    1/1     Running           0          22s
```

`Init:0/1`에서 오래 멈춰 있다면 앱이 아니라 init container의 로그를 봐야 한다.

### ConfigMap과 Secret

이미지는 환경마다 똑같이 쓰고, 달라지는 값은 밖에서 넣는다.
일반 설정은 ConfigMap에, 비밀번호나 토큰은 Secret에 두고 환경 변수나 파일로 컨테이너에 넣어 준다.

어느 쪽으로 넣느냐에 따라 값을 바꿨을 때 결과가 다르다.
같은 ConfigMap을 환경 변수와 파일 두 가지로 넣은 뒤 `blue`를 `green`으로 바꾸고 40초쯤 지나서 확인하면 이렇게 나온다.

```
env=blue file=green
```

환경 변수는 프로세스가 시작할 때 정해지기 때문에 pod를 다시 만들어야 새 값이 들어간다.
파일은 kubelet이 주기적으로 확인해서 바꿔 주지만 바로 바뀌지는 않고, 앱이 파일을 다시 읽어야 효과가 있다.
파일 하나만 골라 넣으려고 `subPath`로 연결했다면 파일로 넣었어도 새 값이 들어오지 않는다.
ConfigMap을 고쳤는데 앱이 그대로라면 먼저 어느 방식으로 넣었는지 보면 된다.

Secret은 이름과 달리 기본 설정에서는 암호화되지 않은 채로 etcd에 저장된다.
값이 base64로 보이는 것도 인코딩일 뿐이라, 저장할 때 암호화하는 설정과 접근 권한 제한은 따로 해야 한다.

## 실행 단계의 상태 확인

컨테이너가 시작되면 kubelet은 프로세스가 살아 있는지 보고, 죽으면 다시 띄운다.
하지만 프로세스는 살아 있는데 앱이 응답하지 않을 수도 있다.
교착 상태에 빠졌거나, 아직 데이터를 불러오는 중이거나, 잠깐 부하가 몰린 경우가 그렇다.
probe는 이런 상태를 확인하는 방법이고, 종류에 따라 실패했을 때 하는 일이 다르다.

| 종류 | 확인 내용 | 실패 시 동작 |
|---|---|---|
| startup probe | 앱이 시작을 마쳤는지 | 컨테이너 재시작. 성공할 때까지 나머지 probe는 실행하지 않는다 |
| liveness probe | 재시작이 필요한 상태인지 | 컨테이너 재시작 |
| readiness probe | 요청을 받을 수 있는지 | 재시작 없이 Service의 트래픽 대상에서 제외 |

처음에 본 `0/1 Running`은 readiness probe를 통과하지 못한 상태다.
nginx가 떠 있는 채로 probe가 확인하는 파일만 지우면, 컨테이너는 재시작되지 않고 EndpointSlice의 `ready`만 `false`로 바뀐다.

```
# 지우기 전
web   1/1   Running   0     23s
10.244.0.5 ready=true

# 지운 뒤
web   0/1   Running   0     30s
10.244.0.5 ready=false
```

반면 liveness probe가 실패하면 kubelet이 컨테이너를 종료하고 다시 띄워서 `RESTARTS`가 올라간다.

그래서 liveness probe에 DB 연결 확인을 넣으면 위험하다.
DB가 잠깐 끊겼을 때 앱을 재시작해도 DB는 돌아오지 않고, 같은 probe를 쓰는 pod가 한꺼번에 재시작되면서 장애가 더 커진다.
**재시작으로 고쳐지는 문제만 liveness probe에 넣고, 기다리면 풀리는 문제는 readiness probe에 넣는다.**

### 시작 시간에 맞춘 probe 설정

시간을 따로 적지 않으면 probe는 10초마다 확인하고, 세 번 연속 실패하면 실패로 본다.
그래서 시작하는 데 60초 걸리는 앱에 기본값 그대로 liveness probe만 걸면 앱이 뜨기도 전에 종료된다.
이런 pod를 띄우면 23초 만에 세 번째 실패가 기록되고, 그 뒤로 재시작만 반복한다.

시작이 느린 앱은 startup probe로 시작할 시간을 따로 준다.

```yaml
startupProbe:
  httpGet: {path: /ready, port: 8080}
  periodSeconds: 5
  failureThreshold: 12   # 5초 × 12번, 시작에 60초까지 준다
livenessProbe:
  httpGet: {path: /live, port: 8080}
  periodSeconds: 10
  failureThreshold: 3    # 약 30초 동안 응답이 없으면 재시작
readinessProbe:
  httpGet: {path: /ready, port: 8080}
  periodSeconds: 5
  failureThreshold: 2    # 약 10초면 트래픽에서 제외
```

시작에 25초 걸리는 앱에 이 설정을 적용하면 재시작 없이 26초 만에 준비 상태가 된다.
startup probe에 줄 시간은 가장 느렸던 시작 시간을 재서 정한다. 여기서는 25초의 두 배가 조금 넘는 60초로 잡았다.
이 시간을 넉넉히 줘도 앱이 먼저 뜨면 바로 다음 단계로 넘어가니 배포가 그만큼 느려지지는 않는다.
반면 liveness probe를 느슨하게 하면 멈춘 앱을 그만큼 늦게 발견한다.
readiness probe가 먼저 실패하게 해 두면, 재시작하기 전에 트래픽부터 빠지고 그사이 회복할 기회도 생긴다.

## 종료 단계의 SIGTERM 처리

새 버전을 배포하거나 pod 수를 줄이면 잘 돌던 pod도 종료된다.
이때 두 가지 일이 동시에 시작된다.

- kubelet이 컨테이너의 1번 프로세스에 SIGTERM을 보낸다. `preStop` hook이 있으면 그걸 먼저 실행한다.
- control plane이 그 pod를 Service의 트래픽 대상에서 뺀다.

앱은 SIGTERM을 받으면 처리하던 요청을 마저 끝내고 스스로 종료해야 한다.
`terminationGracePeriodSeconds`(기본 30초)가 지나도 남아 있으면 SIGKILL로 강제 종료된다.

SIGTERM을 처리하는 pod와 처리하지 않는 pod를 하나씩 지워 보면 차이가 크다.

```
SIGTERM 처리함      0.8초
SIGTERM 처리 안 함  30.9초
```

처리하지 않은 쪽은 30초를 꽉 채우고 강제로 끝났다.
앱에 종료 코드를 넣었는데도 매번 30초가 걸린다면 1번 프로세스가 무엇인지 봐야 한다.
셸 스크립트로 앱을 띄우면 셸이 1번 프로세스가 되어 SIGTERM을 받고, 앱에는 전달되지 않을 수 있다.
이럴 때는 앱이 1번 프로세스가 되도록 실행 방법을 바꾼다.

```dockerfile
# 셸을 거친다
CMD java -jar app.jar
# 앱이 1번 프로세스가 된다
CMD ["java", "-jar", "app.jar"]
```

시작 스크립트가 꼭 필요하다면 마지막 줄을 `exec java -jar app.jar`로 적어서 셸이 앱으로 바뀌게 한다.

### preStop을 이용한 종료 지연

SIGTERM을 잘 처리해도 요청이 일부 실패할 수 있다.
트래픽 대상에서 빠지는 일과 SIGTERM이 동시에 진행되기 때문에, 앱이 먼저 닫히면 그사이에 들어온 요청은 갈 곳이 없다.
그래서 `preStop`에 몇 초 기다리는 단계를 넣어 트래픽이 먼저 끊기게 한다.

```yaml
terminationGracePeriodSeconds: 30
containers:
  - name: web
    image: nginx:1.27
    lifecycle:
      preStop:
        sleep: {seconds: 5}
```

nginx pod 3개에 초당 300건씩 모두 7,500건을 보내면서 배포를 다시 하면 이런 차이가 난다. 요청마다 연결을 새로 맺는 조건이다.

```
preStop 없음   실패 112건 (1.5%)
preStop 5초    실패 0건
```

몇 초가 필요한지는 클러스터마다 다르니, 이렇게 부하를 주면서 배포해 보고 실패가 없어지는 값을 찾는다.
다만 기다리는 시간도 유예 시간에 들어간다.
`preStop`이 5초이고 앱이 정리하는 데 최대 20초가 걸린다면 25초라서 기본 30초 안에 끝나지만, 정리에 40초가 걸리는 앱이라면 `terminationGracePeriodSeconds`를 45초보다 길게 늘려야 한다.
또 이미 맺어 둔 연결은 기다린다고 끊기지 않는다. 오래 유지하는 연결은 앱이 SIGTERM을 받은 뒤 직접 정리해야 한다.

## 마무리

`Running`인데 요청을 받지 못하는 pod는 컨테이너가 떠 있을 뿐, readiness probe를 통과하지 못한 상태다.
쿠버네티스는 앱 안에서 무슨 일이 일어나는지 모르기 때문에, 언제 요청을 받을 수 있고 언제 재시작해야 하는지는 앱이 probe로 알려 줘야 한다.
반대로 종료할 때는 쿠버네티스가 SIGTERM으로 알려 주니 앱이 그 신호를 처리해야 한다.

앱을 pod로 옮길 때는 이 정도를 확인해 보면 된다.

- 설정을 바꾸면 pod를 다시 만들어야 하나, 파일만 바뀌면 되나?
- liveness probe가 실패했을 때 재시작하면 정말 고쳐지나?
- pod를 지웠을 때 30초를 다 채우지 않고 끝나나?

---

# Reference

- [Kubernetes Docs: Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Kubernetes Docs: Pod Lifecycle](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)
- [Kubernetes Docs: Init Containers](https://kubernetes.io/docs/concepts/workloads/pods/init-containers/)
- [Kubernetes Docs: Sidecar Containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Kubernetes Docs: Liveness, Readiness, and Startup Probes](https://kubernetes.io/docs/concepts/workloads/pods/probes/)
- [Kubernetes Docs: Container Lifecycle Hooks](https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/)
- [Kubernetes Docs: Termination of Pods](https://kubernetes.io/docs/concepts/workloads/pods/pod-termination/)
- [Kubernetes Docs: ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [Kubernetes Docs: Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- 빌긴 이브리암, 롤란트 후스, 『쿠버네티스 패턴』, 4장, 5장, 14장, 19장
