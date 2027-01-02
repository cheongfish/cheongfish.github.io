---
title: "[Kubernetes] Network Policy & Egress"
date: 2026-11-23 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network, network-policy, calico, egress]
redirect_from:
  - /k8s-egress/
excerpt: "Network Policy가 왜 필요하고 누가 강제하는지, 클러스터 밖으로 나가는 트래픽은 어떻게 통제하는지 정리한 글"
summary:
  - "network policy는 IP 대신 label selector로 워크로드를 골라서, 클러스터 안의 north-south와 east-west 트래픽을 모두 통제한다."
  - "정책은 쿠버네티스 리소스로 적지만, 어디까지 막을 수 있는지는 클러스터가 쓰는 네트워크 플러그인에 달려 있다."
  - "Calico 정책을 쓰면 클러스터 전역 정책, 우선순위, deny와 log, 호스트 인터페이스 보호까지 쓸 수 있다."
  - "모든 pod에 ingress 규칙을 걸고, egress 규칙과 default deny까지 두는 걸 권장한다."
  - "외부 방화벽과 연동해야 한다면 잘 알려진 IP로 나가게 해주는 egress gateway를 고려하면 된다."
---

## 내부에서 옆으로 이동하는 공격자

Network Model 글에서 모든 pod는 NAT 없이 서로 통신할 수 있고, 격리는 network policy로 정의한다고 적었다.
아무것도 막아 두지 않으면 공격자가 pod 하나에 작은 발판을 잡은 뒤 내부에서 옆으로 이동할 수 있다.

경계 방화벽은 이런 이동을 막지 못해서 network policy가 필요하다.
그럼 네트워크를 보호하는 기본 도구인 이 정책은 누가 강제하고, 어디까지 막을 수 있을까?

## Network Policy의 필요성 {#what-is-network-policy}

예전 엔터프라이즈 네트워크에서는 스위치, 라우터, 방화벽 같은 장비를 어떻게 배치하고 설정하느냐(물리 토폴로지)가 곧 보안 경계였다.
쿠버네티스는 모든 pod가 서로 통신할 수 있는 flat network를 정의해서 이 의존을 끊었다.
대신 보안은 토폴로지와 무관한 network policy로 정의하고, 정책은 IP 주소가 아니라 label selector로 어떤 워크로드가 어떤 워크로드와 통신할 수 있는지 정한다.

경계(perimeter) 방화벽은 지금도 써야 하지만, pod 스케줄링과 pod IP가 계속 바뀌기 때문에 쿠버네티스 트래픽을 클러스터 전체 단위로밖에 다루지 못한다.
게다가 공격자는 경계 안쪽에 작은 발판을 잡으면 내부에서 옆으로 이동(east-west)하면서 더 중요한 대상을 노리는데, 경계 방화벽은 이걸 막지 못한다.

```mermaid
flowchart TB
  I["Internet"] -- "north-south" --> FW["Perimeter Firewall<br/>클러스터 전체 단위로만 통제"]
  FW --> FE["frontend"]
  FE -- "east-west<br/>침해된 pod에서 옆으로 이동:<br/>network policy가 막는 영역" --> BE["backend"]
  BE --> DB["db"]
```

반면 network policy는 클러스터 안에서 직접 적용되니 north-south와 east-west 트래픽이 모두 통제 대상이 된다.
"이 마이크로서비스만 DB에 붙을 수 있다" 같은 의도를 YAML로 적기 때문에, git 워크플로나 CI/CD에 그대로 얹기도 쉽다.

## Kubernetes와 Calico의 Network Policy

쿠버네티스 기본 정책은 `NetworkPolicy` 리소스로 정의하고, 특징은 이렇다.

- namespace 단위로 만든다.
- label selector로 적용할 pod를 고른다.
- 다른 pod, namespace, CIDR과의 트래픽을 허용하는 규칙을 쓴다.
- 규칙에 프로토콜(TCP, UDP, SCTP)과 named port나 포트 번호를 지정한다.

여기서 헷갈리기 쉬운 건 정책이 없을 때의 동작이다.
어떤 정책도 고르지 않은 pod는 모든 트래픽이 허용된다.
정책 하나가 그 pod를 고르는 순간 그 방향(ingress나 egress)은 규칙에 적힌 것만 허용된다.
여러 정책이 같은 pod를 고르면 허용 목록이 더해지고, 한 정책이 다른 정책의 허용을 취소하지는 못한다.

**다만 쿠버네티스 자체는 정책을 강제하지 않고, 강제는 네트워크 플러그인이 한다.**
대부분의 플러그인이 주요 기능은 구현하지만 전부 구현하지는 않는다.
반면 Calico는 전체 기능을 구현하고, 쿠버네티스 network policy의 원래 reference implementation이었다.

Calico는 쿠버네티스 정책을 그대로 적용하면서, namespace 단위인 `NetworkPolicy`와 클러스터 전체에 적용되는 `GlobalNetworkPolicy`를 따로 제공한다.
쿠버네티스 정책에 없는 기능은 이런 것들이다.

- 정책 순서(우선순위) 지정
- 규칙에 deny, log action 사용
- ServiceAccount 매칭, Istio와 Envoy를 쓰면 암호화 identity나 HTTP, gRPC URL 같은 L5-7 조건까지 매칭
- NetworkSet으로 쿠버네티스 밖의 대상을 규칙에서 참조

쿠버네티스 정책은 pod에만 적용되지만, Calico 정책은 적용 대상이 pod, VM, 호스트 인터페이스까지 넓다.
호스트 인터페이스에 정책을 걸면 노드 자체도 보호되는데, 예를 들어 클러스터 밖에서 node port로 들어오는 접근을 막는 식이다.

두 정책은 섞어 써도 되는데, 팀 간 역할을 나눌 때 특히 쓸모가 있다.
보안팀이나 클러스터 운영팀에는 Calico 정책 권한(RBAC)을, 개발팀에는 자기 namespace의 쿠버네티스 정책 권한을 준다.
Calico 규칙은 쿠버네티스 정책보다 먼저 또는 나중에 평가되도록 순서를 정할 수 있고 deny, log도 지원한다.
그래서 운영팀은 큰 규칙을 잡고 개발팀은 자기 서비스의 세부 규칙을 쓰는 식으로 역할이 나뉜다.

## Policy Best Practices

정책을 쓸 때는 들어오는 쪽과 나가는 쪽을 같이 보고, 새로 배포하는 pod에 정책이 빠지는 경우도 생각해 둔다.

### Ingress and Egress

최소한 모든 pod에 ingress 규칙을 걸어서 누가 어떤 포트로 들어올 수 있는지 제한하는 것을 권장한다.
여기에 egress 규칙까지 걸면 pod가 나갈 수 있는 연결도 제한된다.
ingress 규칙은 바깥의 공격으로부터 pod를 보호한다.
반면 egress 규칙은 pod가 침해됐을 때 옆으로 이동하거나(east-west) 데이터를 밖으로 빼내는 것(north-south)을 막아서 pod 바깥을 보호한다.

정책은 pod마다 ingress와 egress 규칙을 모두 담아 하나씩 두는 방식이 흔하다.

```yaml
kind: NetworkPolicy
apiVersion: networking.k8s.io/v1
metadata:
  name: front-end
  namespace: staging
spec:
  podSelector:
    matchLabels:
      app: back-end
  ingress:
    - from:
        - podSelector:
            matchLabels:
              app: front-end
      ports:
        - protocol: TCP
          port: 443
  egress:
    - to:
        - podSelector:
            matchLabels:
              app: database
      ports:
        - protocol: TCP
          port: 27017
```

이 예시에서 헷갈리기 쉬운 부분이 있는데, 정책 이름은 `front-end`지만 실제로 적용되는 대상은 `podSelector`에 있는 `app: back-end` pod다.
그래서 back-end pod는 front-end에서 TCP 443으로 들어오는 연결과, database로 TCP 27017로 나가는 연결만 허용된다.
DNS 조회도 나가는 연결이라 이 정책만 있으면 막힌다. `database`라는 이름으로 접속한다면 DNS를 허용하는 정책이 더 있어야 한다.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
  namespace: staging
spec:
  podSelector: {}            # 이 namespace의 모든 pod
  policyTypes: [Egress]
  egress:
    - to:
        - namespaceSelector:
            matchLabels: {kubernetes.io/metadata.name: kube-system}
          podSelector:
            matchLabels: {k8s-app: kube-dns}
      ports:
        - {protocol: UDP, port: 53}
        - {protocol: TCP, port: 53}
```

DNS는 보통 UDP를 쓰지만 응답이 커서 잘리면 TCP로 다시 묻는다. UDP만 열면 평소에는 잘 되다가 응답이 큰 이름에서만 조회가 실패할 수 있어서 둘 다 연다.
허용 목록은 더해지니 앞의 정책을 고치지 않고 이 정책만 추가하면 된다.
DNS 정책이 빠졌을 때는 IP로는 붙는데 이름으로는 시간 초과가 난다. 정책을 건 뒤에 연결이 안 되면 이 차이부터 확인해 볼 만하다.

### Default Deny

default deny 정책을 두면 명시적으로 허용하지 않은 트래픽은 모두 막힌다.
새 pod를 배포할 때마다 정책도 같이 써야 하니, 위의 모범 사례가 자연스럽게 지켜진다.
쿠버네티스 정책으로는 모든 pod를 고르고 허용 규칙을 비워 두면 된다.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny
  namespace: staging
spec:
  podSelector: {}
  policyTypes: [Ingress, Egress]
```

다만 이 정책은 namespace마다 하나씩 있어야 한다. 새 namespace를 만들면서 빠뜨리면 그 안의 pod는 모두 열려 있다.
Calico `GlobalNetworkPolicy`로 만들면 namespace가 생길 때마다 정책을 만들 필요가 없고, DNS 조회 같은 예외를 같이 넣어두면 편하다.

```yaml
apiVersion: projectcalico.org/v3
kind: GlobalNetworkPolicy
metadata:
  name: default-app-policy
spec:
  namespaceSelector: has(projectcalico.org/name) && projectcalico.org/name not in {"kube-system", "calico-system"}
  types:
    - Ingress
    - Egress
  egress:
    - action: Allow
      protocol: UDP
      destination:
        selector: k8s-app == "kube-dns"
        ports:
          - 53
    - action: Allow
      protocol: TCP
      destination:
        selector: k8s-app == "kube-dns"
        ports:
          - 53
```

시스템 namespace를 뺀 모든 pod의 트래픽을 막고, kube-dns로 가는 53번 포트(DNS 조회)만 열어둔 정책이다.

### 운영 중인 클러스터의 적용 순서

이미 서비스가 돌고 있는 클러스터에 default deny를 바로 걸면, 정책을 아직 쓰지 않은 통신이 한꺼번에 끊긴다.
Calico에는 실제로 막지 않고 결과만 미리 보는 staged policy가 있다.
위의 정책에서 `kind`만 `StagedGlobalNetworkPolicy`로 바꾸면 된다.

같은 내용을 staged로 걸면 pod 사이의 연결이 그대로 되고, `GlobalNetworkPolicy`로 바꿔 걸면 바로 시간 초과가 난다.
이 정책을 실제로 걸었다면 어떤 연결이 막혔을지는 Calico의 웹 콘솔 Whisker에서 flow log의 `policies.pending` 항목으로 확인한다.

1. staged로 걸어 두고, 막힐 연결 가운데 필요한 것을 찾는다.
2. 필요한 연결마다 허용 정책을 쓴다.
3. 막힐 연결에 필요한 것이 더 없으면 같은 내용의 `GlobalNetworkPolicy`로 바꾼다.

월말 배치처럼 가끔만 일어나는 통신은 며칠 지켜봐서는 보이지 않는다.
이런 작업이 있다면 한 번 돌 때까지 기다리거나, 작업 목록을 따로 확인해서 정책을 미리 써 둬야 한다.

## 클러스터 밖으로 나가는 트래픽의 통제 {#what-is-kubernetes-egress}

들어오는 트래픽에는 Ingress 리소스가 있지만, 쿠버네티스에 Egress 리소스는 없다.
그래서 pod에서 클러스터 밖으로 나가는 연결을 네트워크 수준에서 어떻게 다룰지는 클러스터가 쓰는 CNI 플러그인이 정하고, service mesh를 쓰면 그 위에 동작이 더해진다.

### Restricting Egress Traffic

쿠버네티스 network policy로 특정 외부 리소스만 허용하려고 하면, 외부 리소스를 IP 주소나 IP 대역으로만 적어야 한다는 한계가 있다.
그래서 외부 리소스의 IP가 바뀌면 그 IP를 쓴 정책을 전부 고쳐야 한다.
이 문제를 피하려면 Calico NetworkSet을 쓰거나, Calico Enterprise의 도메인 이름 규칙을 쓰면 된다.

NetworkSet은 IP 묶음에 label을 붙인 리소스다. 정책은 IP 대신 그 label을 가리킨다.

```yaml
apiVersion: projectcalico.org/v3
kind: NetworkSet
metadata:
  name: partner-api
  namespace: staging
  labels:
    role: partner-api
spec:
  nets:
    - 203.0.113.10/32
---
apiVersion: projectcalico.org/v3
kind: NetworkPolicy
metadata:
  name: allow-partner-api
  namespace: staging
spec:
  selector: app == "back-end"
  types: [Egress]
  egress:
    - action: Allow
      protocol: TCP
      destination:
        selector: role == "partner-api"
        ports: [443]
```

상대 회사의 IP가 바뀌면 NetworkSet의 `nets`만 고친다. 이 label을 쓰는 정책이 몇 개든 손대지 않아도 된다.
그래도 IP가 바뀌었다는 사실은 누군가 알려 줘야 한다. CDN 뒤에 있어 IP가 수시로 바뀌는 API라면 NetworkSet으로도 따라가기 어려우니 도메인 이름으로 규칙을 쓸 수 있는 제품을 검토한다.

경계 방화벽으로도 특정 외부 IP 대역이나 서비스로만 나가게 할 수 있다.
다만 경계 방화벽은 보통 pod를 하나하나 구분하지 못해서 클러스터의 모든 pod에 같은 규칙이 적용된다.
**방어를 한 겹 더하는 의미는 있지만 network policy를 대신할 수는 없다.**

### Egress Gateways

pod IP는 계속 바뀌고, 밖으로 나갈 때 SNAT까지 걸리면 출발지가 노드 IP로 보인다.
그래서 방화벽에서 namespace별로 다른 규칙을 걸고 싶어도 구분할 방법이 없다.
이럴 때는 나가는 연결을 하나 이상의 egress gateway로 보내면 된다.
gateway가 SNAT를 하기 때문에 외부에서는 연결이 gateway에서 온 것으로 보이고, 방화벽은 잘 알려진 gateway IP에 규칙을 걸 수 있다.

```mermaid
flowchart LR
  F["ns: finance"] --> G1["EGW 10.10.10.1"]
  W["ns: web"] --> G2["EGW 10.10.10.2"]
  G1 --> FW["방화벽"]
  G2 --> FW
  FW -- "10.10.10.1 → 허용" --> DB["DB"]
  FW -- "10.10.10.2 → 허용" --> NET["Internet"]
```

egress gateway는 쿠버네티스 자체 개념이 아니라 일부 네트워크 구현과 service mesh가 제공하는 기능이다.
Calico Enterprise는 egress gateway에 더해 namespace(또는 개별 pod)를 특정 gateway에 연결하는 기능을 제공해서, 방화벽이 pod IP를 몰라도 namespace 단위로 통제하게 해준다.

egress gateway 대신 Calico로 namespace, 노드, 또는 pod 단위로 pod IP 대역을 정해두는 방법도 있다.
outgoing NAT가 필요 없는 환경이라면 방화벽이 들어오는 트래픽과 나가는 트래픽 모두에서 쿠버네티스와 아주 단순하게 연동된다.
다만 namespace마다 IP 대역을 나눠줄 만큼 주소 공간이 넉넉해야 해서, 대규모 환경에서는 IP 대역이 모자랄 수 있다.
그럴 땐 egress gateway가 더 낫다.

## 마무리

정책은 쿠버네티스 리소스로 적지만 강제하는 건 네트워크 플러그인이라, 어디까지 막을 수 있는지도 플러그인이 무엇을 구현했는지에 달려 있다.
쿠버네티스 정책은 pod에 허용 규칙을 거는 데까지고, 우선순위나 deny, 호스트 보호까지 필요하면 Calico 정책을 함께 쓰면 된다.

무엇부터 할지 고민된다면 모든 pod에 ingress 규칙을 거는 것에서 시작해 egress 규칙과 default deny로 넓혀 가면 된다.
이미 운영 중인 클러스터라면 default deny는 막힐 연결을 미리 확인한 뒤에 건다.
경계 방화벽에서도 나눠서 통제해야 한다면, 그다음에 egress gateway처럼 방화벽이 알아볼 수 있는 IP를 만들어 주는 방법을 더한다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 3, 6
- [Kubernetes Docs: Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Calico Docs: Staged network policies](https://docs.tigera.io/calico/latest/network-policy/staged-network-policies)
- [Calico Docs: Network set](https://docs.tigera.io/calico/latest/reference/resources/networkset)
- [RFC 7766: DNS Transport over TCP](https://www.rfc-editor.org/rfc/rfc7766.html)
