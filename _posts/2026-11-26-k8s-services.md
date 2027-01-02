---
title: "[Kubernetes] Services & Ingress"
date: 2026-11-26 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network, service, kube-proxy, ingress]
redirect_from:
  - /k8s-ingress/
excerpt: "Service 타입별 동작과 source IP를 지키는 방법, 그 위에서 HTTP 요청을 나누는 Ingress까지 정리한 글"
summary:
  - "ClusterIP는 목적지만 바꾸기(DNAT) 때문에 backend pod가 원래 client pod를 그대로 본다."
  - "NodePort와 LoadBalancer로 들어온 연결은 기본 설정에서 backend pod가 외부 client IP를 볼 수 없다."
  - "source IP를 지키려면 `externalTrafficPolicy: Local`이나 Calico eBPF native service handling을 쓴다."
  - "Ingress는 Service 위에서 L5-7 load balancing을 하고, 여러 HTTP, HTTPS 서비스를 외부 IP 하나로 묶을 때 쓴다."
  - "in-cluster ingress는 확장성과 선택지가 넓고, external ingress는 운영 부담이 적은 대신 클라우드 한도에 묶인다."
---

## client IP 대신 찍힌 노드 IP

클러스터 밖에서 Service로 들어온 연결은 backend pod에서 보면 출발지가 client IP가 아니라 노드 IP로 찍히는 경우가 있다.
Service 타입에 따라 NAT가 다르게 걸리기 때문인데, pod가 누구와 통신할 수 있는지 정하는 network policy로 무엇을 막을 수 있는지도 여기에 따라 달라진다.
NAT(SNAT, DNAT) 개념이 이 글 전체에 계속 나오니 [Network Model 글의 NAT Outgoing](/k8s-network-model/#nat-outgoing)을 먼저 보고 오는 것을 추천한다.

출발지가 노드 IP로 찍히는 상태에서 특정 client만 허용하는 정책을 적어도 의도한 대로 막히지 않는다.
Ingress까지 앞에 두면 backend pod에서 보이는 출발지는 또 달라진다.

## Kubernetes Service의 개념과 Cluster IP {#what-are-kubernetes-services}

Service는 pod 묶음에 대한 접근을 하나의 네트워크 서비스로 추상화한 것이고, 묶음은 보통 label selector로 정한다.
client가 Service로 연결하면 그 연결은 뒤에 있는 pod 중 하나로 나눠진다.

주요 타입은 세 가지다.

- ClusterIP: 클러스터 안에서 service에 접근하는 일반적인 방법
- NodePort: 클러스터 밖에서 접근하는 가장 기본적인 방법
- LoadBalancer: 외부 load balancer를 써서 클러스터 밖에서 접근하는 좀 더 정교한 방법

기본 타입이 ClusterIP다.
service는 Cluster IP라는 virtual IP로 클러스터 안에서 접근하고, 이 IP는 `my-svc.my-namespace.svc.cluster-domain.example` 같은 DNS 이름으로 찾을 수 있다.
뒤의 pod가 바뀌어도 DNS 이름과 Cluster IP는 service가 살아 있는 동안 그대로다.

보통 kube-proxy가 모든 노드에서 돌면서 Cluster IP로 가는 연결을 가로채 뒤의 pod 중 하나로 보낸다.
이때 연결이 고른 pod로 가도록 DNAT로 목적지를 Cluster IP에서 그 pod의 IP로 바꾼다.
응답 패킷은 돌아가는 길에 NAT가 되돌려진다.

```mermaid
flowchart LR
  C["client pod"] -- "dst = ClusterIP" --> K["kube-proxy: DNAT"]
  K -- "dst = pod IP<br/>src는 그대로 client pod" --> B["backend pod"]
```

**network policy는 Cluster IP가 아니라 pod 기준으로 적용된다.**
client pod의 egress 정책이 DNAT가 끝나서 목적지가 이미 backend pod로 바뀐 뒤에 평가되기 때문이다.
다만 이 순서는 Calico를 기준으로 한 설명이다. 쿠버네티스는 주소 변환과 정책 중 무엇이 먼저인지 정해 두지 않아서 다른 CNI를 쓴다면 확인해야 한다.
반면 출발지는 바뀌지 않으니, backend pod의 ingress 정책은 원래 client pod를 출발지로 보게 된다.

## External Access

Cluster IP는 클러스터 안에서 접근하는 방법이라, 밖에서 들어오는 연결은 보통 NodePort나 LoadBalancer로 받는다.
기본 설정에서는 어느 쪽이든 node port를 거치면서 backend pod가 원래 client IP를 볼 수 없게 된다.

### Node Port Services

클러스터 밖에서 service에 접근하는 가장 기본적인 방법이 NodePort다.
클러스터의 모든 노드에 포트 하나를 예약해두고 그 포트로 service에 접근하게 하는데, 여기서도 kube-proxy가 연결을 가로채 pod로 보낸다.

이때는 목적지(노드 IP와 node port)를 pod IP와 `targetPort`로 바꾸는 것에 더해, 응답이 원래 노드를 거쳐 돌아오게 하려고 출발지도 client IP에서 노드 IP로 바꾼다(SNAT).
NAT를 되돌리는 데 필요한 connection tracking 상태를 NAT를 한 노드만 갖고 있기 때문이다.

```mermaid
flowchart LR
  C["client"] --> NA["Node A:NodePort<br/>DNAT + SNAT"]
  NA -- "src = Node A IP" --> P
  subgraph NB["Node B"]
    P["pod"]
  end
```

주소를 넣어 보면 무엇이 바뀌는지 분명하다. client는 `198.51.100.7`, Node A는 `10.0.0.1`, pod는 `10.244.2.5`이고 node port는 `30080`이라고 하자.

```text
                        출발지               목적지
client가 보낸 패킷       198.51.100.7:51000   10.0.0.1:30080
Node A를 지난 패킷       10.0.0.1:40321       10.244.2.5:8080
```

pod는 `10.0.0.1`로 응답하고, Node A가 주소를 되돌려 client에게 보낸다.
출발지를 바꾸지 않으면 pod의 응답이 Node A를 거치지 않고 client로 바로 가는데, client는 `10.0.0.1`에 요청했으니 `10.244.2.5`에서 온 응답을 받아들이지 않는다.

출발지가 노드 IP로 바뀌었기 때문에, backend pod의 ingress 정책은 원래 client IP를 볼 수 없다.
**그래서 정책으로는 목적지 프로토콜과 포트 정도만 제한할 수 있고, client IP 기준으로는 막을 수 없다.**
이 한계는 뒤에서 설명할 `externalTrafficPolicy`나 Calico eBPF dataplane의 native service handling으로 우회하면 된다.

### Load Balancer Services

LoadBalancer 타입은 외부 network load balancer(NLB)로 service를 노출한다.
어떤 NLB가 쓰이는지는 퍼블릭 클라우드 제공자나, 온프렘이라면 연동된 하드웨어 load balancer에 따라 다르다.

클라이언트는 NLB의 특정 IP로 접근하고, NLB는 기본적으로 노드들에 고르게 나눠서 각 노드의 service node port로 보낸다.
대부분 NLB는 client IP를 그대로 넘긴다.
하지만 결국 node port를 거치기 때문에 backend pod는 client IP를 볼 수 없고, network policy에도 같은 한계가 생긴다.

node port나 NLB 대신 service IP를 BGP로 광고하는 방법도 있다.
하부 네트워크가 BGP를 지원해야 해서 보통은 온프렘 환경에서 Calico나 MetalLB로 쓴다.

## Source IP Preservation

기본적으로 NodePort든 LoadBalancer든 BGP 광고든, 클러스터 밖에서 들어온 연결은 pod가 어느 노드에 있든 상관없이 모든 backend pod에 고르게 나눠진다.
반면 `externalTrafficPolicy: Local`을 설정하면 연결을 들어온 노드에 있는 backend pod에만 보낸다.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: shop
spec:
  type: LoadBalancer
  externalTrafficPolicy: Local   # 기본값은 Cluster
  selector:
    app: shop
  ports:
    - port: 80
      targetPort: 8080
```

LoadBalancer나 Calico의 service IP 광고와 같이 쓰면, 트래픽은 backend pod가 하나 이상 있는 노드로만 간다.
그래서 노드 사이를 한 번 더 건너는 hop이 줄어든다.
**무엇보다 source IP가 pod까지 그대로 유지되니 network policy로 특정 외부 client를 제한할 수 있게 된다.**

### externalTrafficPolicy: Local의 제약

`Local`에서는 backend pod가 없는 노드로 들어온 연결은 다른 노드로 넘기지 않고 버린다.
그래서 load balancer가 health check로 그런 노드를 빼 줘야 하는데, 모든 load balancer가 이 모드를 지원하지는 않는다.

부하도 한쪽으로 쏠릴 수 있다. Node A에 pod가 1개, Node B에 3개 있고 load balancer가 두 노드에 절반씩 보낸다고 하자.
Node A의 pod는 혼자 전체의 50%를 받고, Node B의 pod는 50%를 셋이 나눠 약 17%씩 받는다. `Cluster`였다면 모두 25%씩이다.
pod anti-affinity로 backend pod를 노드마다 고르게 퍼뜨리면 줄일 수 있지만, 배포가 조금 복잡해진다.

### Calico eBPF dataplane의 직접 처리

표준 kube-proxy 대신 Calico eBPF dataplane이 service를 직접 처리하게 할 수도 있다.
이렇게 하면 source IP가 유지되어 network policy가 단순해지고, DSR(Direct Server Return)로 응답 트래픽의 hop도 줄어든다.
토폴로지와 상관없이 고르게 부하를 나누면서 kube-proxy보다 CPU와 지연도 적다.
eBPF dataplane은 eBPF 글에서 따로 정리했다.

## Ingress를 이용한 HTTP 라우팅 {#what-is-kubernetes-ingress}

Service는 L3-4에서 연결을 나눠주기 때문에 HTTP 요청의 도메인이나 URL path까지 보지는 않는데, 이걸 보고 요청을 나눠주는 게 Ingress다.
특정 도메인이나 URL로 들어온 HTTP, HTTPS 요청을 쿠버네티스 service로 연결해주고, service로 보내기 전에 SSL/TLS를 종료할 수도 있다.
실제 동작은 어떤 Ingress Controller를 쓰느냐에 따라 다른데, controller는 Ingress 리소스를 지켜보다가 거기에 맞게 ingress load balancer를 만들고 설정한다.

쇼핑몰의 장바구니와 결제를 도메인 하나로 묶는다면 이렇게 적는다.

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
spec:
  ingressClassName: example-lb    # 설치한 controller의 이름
  tls:
    - hosts: [shop.example.com]
      secretName: shop-tls
  rules:
    - host: shop.example.com
      http:
        paths:
          - path: /cart
            pathType: Prefix
            backend:
              service: { name: cart, port: { number: 80 } }
          - path: /pay
            pathType: Prefix
            backend:
              service: { name: payment, port: { number: 80 } }
```

controller가 설치되어 있지 않으면 이 리소스를 만들어도 아무 일도 일어나지 않는다.

ingress load balancer는 들어온 연결을 끝내고(terminate) 개별 HTTP, HTTPS 요청을 들여다본 뒤, backend pod로 별도의 연결을 맺어서 보낸다.

```mermaid
flowchart LR
  C["client"] == "conn1" ==> LB["Ingress LB (L7)"]
  LB == "conn2" ==> S["service"] --> BP["backend pods"]
  LB -- "shop.example.com/cart" --> CS["cart service"]
  LB -- "shop.example.com/pay" --> PS["payment service"]
```

**그래서 backend pod에 건 network policy는 "load balancer에서 온 연결만 허용"까지는 할 수 있지만, 원래 client를 기준으로 제한할 수는 없다.**

Ingress를 쓰는 건 주로 HTTP, HTTPS 서비스 여러 개를 외부 IP 하나로 노출하고 싶을 때다.
URL path나 도메인별로 다른 서비스로 보낼 수 있어서, 서비스마다 외부 IP를 따로 주는 것보다 client 쪽 설정이 훨씬 단순해진다.
반대로 애플리케이션이 앞단의 "front end" 마이크로서비스 하나로만 노출된다면 Service만으로 충분할 가능성이 크다.
구조도 단순하고, network policy로 특정 client만 허용하기도 쉽다.

Ingress 구현은 load balancing을 어디서 하느냐에 따라 in-cluster와 external로 나뉜다.

### In-cluster Ingress

클러스터 안의 pod에서 소프트웨어 load balancer를 돌리는 방식이다.
오랫동안 커뮤니티의 ingress-nginx가 대표적이었다.
하지만 [2026년 3월까지만 유지보수하고 은퇴](https://www.kubernetes.io/blog/2025/11/11/ingress-nginx-retirement/)했기 때문에 새로 도입한다면 다른 controller나 Gateway API 구현을 골라야 한다.
in-cluster 방식은 쿠버네티스가 허용하는 한계까지 수평 확장되고, load balancing 알고리즘이나 보안 옵션 같은 요구에 맞는 controller를 골라 쓰면 된다는 게 장점이다.

ingress pod까지 트래픽을 가져오려면 ingress pod 자체를 쿠버네티스 service로 노출하면 된다.
흔한 방식은 외부 NLB나 service IP 광고에 `externalTrafficPolicy: Local`을 같이 쓰는 것이다.
이렇게 하면 hop이 줄고 client source IP가 유지되어서 ingress pod 쪽에 특정 client만 허용하는 network policy를 걸 수 있다.

```mermaid
flowchart LR
  C["client"] --> NLB["NLB"]
  NLB -- "Local: ingress pod 있는 노드로만<br/>src = client IP 유지" --> IP["ingress pod"]
  IP -- "새 연결<br/>src = ingress pod" --> BP["backend pod"]
```

### External Ingress

클러스터 밖의 application load balancer(ALB)를 쓰는 방식이다.
대부분의 클라우드 제공자는 자기 ALB를 자동으로 만들고 관리해주는 ingress controller를 제공한다.
운영 부담을 클라우드가 가져간다는 게 장점이다.
반면 in-cluster 방식보다 기능 선택지가 적을 수 있고 노출할 수 있는 service 수가 클라우드별 한도에 묶인다는 게 단점이다.

대부분 ALB는 기본적으로 해당 service의 node port를 거쳐서 backend pod로 트래픽을 보낸다.
일부 클라우드는 node port나 kube-proxy를 거치지 않고 backend pod로 바로 보내는 모드도 지원하고, 이때는 node port가 다른 노드의 pod로 보내면서 생기는 두 번째 hop이 사라진다.
다만 backend pod가 수백 개 단위로 많아지면 ALB가 대상으로 삼을 수 있는 IP 수 한도를 넘을 수 있다.
이런 규모라면 in-cluster 방식이 더 잘 맞는다.

### X-Forwarded-For를 이용한 client IP 확인

in-cluster든 external이든 backend pod에는 원래 client IP가 연결의 출발지로 보이지 않는다.
특정 client만 받으려면 ingress load balancer 쪽에서 막는다. backend 앱이 client IP를 알아야 한다면 HTTP 프록시가 주소를 적어 주는 `X-Forwarded-For` 헤더를 읽는다.
하지만 이 헤더는 client도 마음대로 채워 보낼 수 있다.

```text
X-Forwarded-For: 10.0.0.99, 198.51.100.7
                 client가 지어낸 값   ingress가 적은 실제 주소
```

앞에 믿을 수 있는 프록시가 ingress 하나뿐이라면 맨 오른쪽 값이 실제 주소다. 맨 왼쪽 값을 접근 제한에 쓰면 쉽게 속는다.

## 마무리

backend pod에 노드 IP가 찍히는 건 외부 연결이 node port를 거치면서 SNAT까지 걸리기 때문이고, 클러스터 안에서 Cluster IP로 접근할 때는 원래 client pod가 그대로 보인다.
Ingress를 거치면 load balancer가 연결을 새로 맺으니 backend pod에서 보이는 연결의 출발지는 원래 client가 아니고, 헤더로 전해진 주소는 누가 적었는지까지 따져야 한다.
그래서 client IP를 기준으로 막는 정책을 쓰려면, 정책을 적기 전에 트래픽이 어떤 경로로 들어오는지부터 봐야 한다.

밖으로 여는 서비스가 하나뿐이라면 Service만으로 충분한지 먼저 보고, 도메인이나 URL path로 나눠야 한다면 Ingress를 쓰면 된다.
이때 in-cluster와 external 중 무엇을 쓸지는 운영 부담과 확장성을 보고 고르면 된다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 4, 5
- [Kubernetes Docs: Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Kubernetes Docs: Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Kubernetes Docs: Using Source IP](https://kubernetes.io/docs/tutorials/services/source-ip/)
- [Kubernetes Docs: Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [MDN: X-Forwarded-For](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/X-Forwarded-For)
