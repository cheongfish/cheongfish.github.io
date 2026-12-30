---
title: "[Kubernetes] Services"
date: 2026-11-26 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network, service, kube-proxy]
excerpt: "ClusterIP, NodePort, LoadBalancer 세 가지 Service의 동작과 network policy와의 관계, source IP를 지키는 방법을 정리한 글"
summary:
  - "ClusterIP는 목적지만 바꾸기(DNAT) 때문에 backend pod가 원래 client pod를 그대로 본다."
  - "NodePort와 LoadBalancer는 출발지도 노드 IP로 바꾸기(SNAT) 때문에 backend pod가 외부 client IP를 볼 수 없다."
  - "source IP를 지키려면 `externalTrafficPolicy:local`이나 Calico eBPF native service handling을 쓴다."
  - "network policy가 평가되는 기준은 언제나 Cluster IP가 아니라 pod다."
---

클러스터 밖에서 Service로 들어온 연결은 backend pod에서 보면 출발지가 client IP가 아니라 노드 IP로 찍히는 경우가 있다.
Service 타입에 따라 NAT가 다르게 걸리기 때문인데, 이 차이가 network policy로 무엇을 제한할 수 있는지까지 바꾼다.
NAT(SNAT, DNAT) 개념이 이 글 전체에 계속 나오니 Network Basics 글을 먼저 보고 오는 것을 추천한다.

## Kubernetes Service의 개념과 타입 {#what-are-kubernetes-services}

Service는 pod 묶음에 대한 접근을 하나의 네트워크 서비스로 추상화한 것이고, 묶음은 보통 label selector로 정한다.
client가 Service로 연결하면 그 연결은 뒤에 있는 pod 중 하나로 나눠진다.

주요 타입은 세 가지다.

- ClusterIP: 클러스터 안에서 service에 접근하는 일반적인 방법
- NodePort: 클러스터 밖에서 접근하는 가장 기본적인 방법
- LoadBalancer: 외부 load balancer를 써서 클러스터 밖에서 접근하는 좀 더 정교한 방법

## Cluster IP Services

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
반면 출발지는 바뀌지 않으니, backend pod의 ingress 정책은 원래 client pod를 출발지로 보게 된다.

## External Access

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

출발지가 노드 IP로 바뀌었기 때문에, backend pod의 ingress 정책은 원래 client IP를 볼 수 없다.
**그래서 정책으로는 목적지 프로토콜과 포트 정도만 제한할 수 있고, client IP 기준으로는 막을 수 없다.**
이 한계는 뒤에서 설명할 `externalTrafficPolicy`나 Calico eBPF dataplane의 native service handling으로 우회하면 된다.

### Load Balancer Services

LoadBalancer 타입은 외부 network load balancer(NLB)로 service를 노출한다.
어떤 NLB가 쓰이는지는 퍼블릭 클라우드 제공자나, 온프렘이라면 연동된 하드웨어 load balancer에 따라 다르다.

클라이언트는 NLB의 특정 IP로 접근하고, NLB는 기본적으로 노드들에 고르게 나눠서 각 노드의 service node port로 보낸다.
대부분 NLB는 client IP를 그대로 넘긴다.
하지만 결국 node port를 거치기 때문에 backend pod는 client IP를 볼 수 없고, network policy에도 같은 한계가 생긴다.

### Advertising Service IPs

node port나 NLB 대신 service IP를 BGP로 광고하는 방법도 있다.
다만 하부 네트워크가 BGP를 지원해야 해서 보통은 Top of Rack 라우터가 있는 온프렘 환경에서 쓴다.
Calico는 service의 Cluster IP나 External IP를 광고할 수 있고, Calico를 네트워크 플러그인으로 쓰지 않는다면 MetalLB가 비슷한 기능을 제공한다.

## Source IP Preservation

### externalTrafficPolicy:local

기본적으로 NodePort든 LoadBalancer든 BGP 광고든, 클러스터 밖에서 들어온 연결은 pod가 어느 노드에 있든 상관없이 모든 backend pod에 고르게 나눠진다.
반면 `externalTrafficPolicy:local`을 설정하면 연결을 들어온 노드에 있는 backend pod에만 보낸다.

LoadBalancer나 Calico의 service IP 광고와 같이 쓰면, 트래픽은 backend pod가 하나 이상 있는 노드로만 간다.
그래서 노드 사이를 한 번 더 건너는 hop이 줄어든다.
**무엇보다 source IP가 pod까지 그대로 유지되니 network policy로 특정 외부 client를 제한할 수 있게 된다.**

다만 LoadBalancer와 같이 쓰려 해도 모든 load balancer가 이 모드를 지원하지는 않는다.
service IP 광고와 같이 쓰면 부하가 얼마나 고르게 나눠지는지가 토폴로지에 따라 달라진다.
이때 pod anti-affinity로 backend pod를 고르게 퍼뜨릴 수 있지만, 배포가 조금 복잡해진다.

### Calico eBPF Native Service Handling

표준 kube-proxy 대신 Calico eBPF dataplane이 service를 직접 처리하게 할 수도 있다.
이렇게 하면 source IP가 유지되어 network policy가 단순해지고, DSR(Direct Server Return)로 응답 트래픽의 hop도 줄어든다.
토폴로지와 상관없이 고르게 부하를 나누면서 kube-proxy보다 CPU와 지연도 적다.
eBPF dataplane은 eBPF 글에서 따로 정리했다.

## 마무리

backend pod에 노드 IP가 찍히는 건 외부 연결이 node port를 거치면서 SNAT까지 걸리기 때문이고, 클러스터 안에서 Cluster IP로 접근할 때는 원래 client pod가 그대로 보인다.
그래서 client IP를 기준으로 막는 정책을 쓰려면, 정책을 적기 전에 트래픽이 어떤 경로로 들어오는지부터 봐야 한다.

외부 client의 IP가 필요하다면 `externalTrafficPolicy:local`이나 Calico eBPF dataplane을 쓰면 된다.
다만 `externalTrafficPolicy:local`을 고를 때는 쓰는 load balancer가 이 모드를 지원하는지, 부하가 고르게 나눠지는지를 함께 확인해야 한다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 4
- [Kubernetes Docs: Service](https://kubernetes.io/docs/concepts/services-networking/service/)
