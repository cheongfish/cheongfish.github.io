---
title: "[Kubernetes] Network Model"
date: 2026-11-19 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network, cni]
excerpt: "쿠버네티스 네트워크 모델과 CNI, 클러스터 DNS, NAT outgoing, dual stack을 정리한 글"
summary:
  - "모든 pod는 자기 IP를 갖고, 클러스터 안의 다른 pod와 NAT 없이 pod IP로 통신한다."
  - "격리는 network policy로 정의하니 네트워크 자체는 단순하게(flat network) 유지된다."
  - "실제 연결은 CNI 플러그인이 맡는데, 주로 pod를 네트워크에 붙이는 network plugin과 pod IP를 할당하는 IPAM plugin을 쓴다."
  - "namespace `bar`의 service `foo`는 같은 namespace에서는 `foo`로, 다른 namespace에서는 `foo.bar`로 찾는다."
  - "pod IP가 밖에서 라우팅되지 않으면 노드가 SNAT로 출발지를 노드 IP로 바꿔서 바깥과 통신한다."
---

쿠버네티스에서는 pod가 다른 노드에 있는 pod와도 NAT 없이 pod IP로 통신한다.
이 규칙은 쿠버네티스의 네트워크 모델이 정하고, 실제 연결은 CNI 플러그인이 맡는다.
계층, NAT 같은 기초 개념이 낯설다면 앞 글인 Network Basics를 먼저 보고 오는 것을 추천한다.

## Kubernetes Network Model

쿠버네티스 네트워크 모델은 네 가지를 정해두고 있다.

- 모든 pod는 자기 IP를 하나씩 갖는다.
- pod 안의 컨테이너들은 pod IP를 같이 쓰고, 서로 자유롭게 통신한다.
- pod는 클러스터 안의 다른 모든 pod와 pod IP로 통신할 수 있다(NAT 없이).
- 격리(어떤 pod가 누구와 통신할 수 있는지)는 network policy로 정의한다.

결과적으로 pod는 VM이나 호스트처럼(각자 고유 IP), pod 안의 컨테이너는 그 VM 안에서 도는 프로세스처럼(같은 network namespace, 같은 IP) 다룰 수 있다.
그래서 VM에서 돌던 애플리케이션을 쿠버네티스로 옮기기가 쉬워진다.

격리를 네트워크 구조가 아니라 정책으로 정의하기 때문에 네트워크 자체는 단순하게 유지된다.
이런 형태를 flat network라고 부르기도 한다.
격리를 담당하는 정책은 다음 글인 Network Policy에서 따로 정리한다.

```mermaid
flowchart LR
  subgraph N1["Node 1"]
    subgraph PA["Pod A 10.244.1.5"]
      X["container x"] <-- "localhost 공유" --> Y["container y"]
    end
  end
  subgraph N2["Node 2"]
    PC["Pod C 10.244.2.9"]
  end
  PA <-- "pod IP 그대로, NAT 없음" --> PC
```

아주 드물게 필요한 경우를 위해 호스트 포트를 pod로 연결하거나(hostPort), pod를 호스트의 network namespace에서 바로 띄워 호스트 IP를 같이 쓰게 하는 방법(hostNetwork)도 지원한다.

## Kubernetes Network Implementations

쿠버네티스는 이 네트워크 모델을 직접 구현하지 않아서, CNI(Container Network Interface) API로 붙는 플러그인이 필요하다.
예전에는 아주 기본적인 연결만 제공하는 kubenet이 들어 있었지만 1.24에서 제거됐다.
CNI 플러그인은 종류가 많은데, 그중 주로 쓰이는 건 pod를 네트워크에 연결하는 network plugin과 pod IP를 할당하는 IPAM(IP Address Management) plugin이다.

Calico는 두 가지를 다 제공하고, AWS, Azure, Google의 network CNI나 host-local IPAM과 같이 쓸 수도 있어서 환경에 맞게 조합을 골라 쓰면 된다.

## Services and DNS

### Kubernetes Services

Service는 pod 묶음에 대한 접근을 하나의 네트워크 서비스로 추상화한 것이다.
pod 묶음은 보통 label selector로 정하고, 클러스터 안에서는 virtual IP로 보이며, kube-proxy가 이 virtual IP로 오는 연결을 뒤의 pod들에 나눠준다.
뒤에 있는 pod가 생기고 사라져도 DNS 이름과 virtual IP는 service가 살아 있는 동안 바뀌지 않는다.

반면 클러스터 밖에서 접근하게 하려면 모든 노드의 특정 포트로 여는 node port나, 외부 load balancer가 주는 virtual IP를 쓰면 된다.
Service는 내용이 많아서 Services 글에서 따로 정리했다.

### Kubernetes DNS

클러스터마다 DNS 서비스가 있고, 모든 pod와 service를 DNS로 찾을 수 있다.

```
Service : my-svc.my-namespace.svc.cluster-domain.example
Pod     : pod-ip-address.my-namespace.pod.cluster-domain.example
```

DNS 서비스 자체도 쿠버네티스 Service로 만들어져 있고, 뒤에서 DNS 서버 pod(보통 CoreDNS)가 다른 pod처럼 스케줄되어 돈다.
pod는 이 DNS 서비스를 쓰도록 설정되는데, search list에 자기 namespace와 클러스터 기본 도메인이 들어 있다.

그래서 namespace `bar`에 `foo`라는 service가 있으면, 같은 namespace의 pod는 `foo`로, 다른 namespace의 pod는 `foo.bar`로 부를 수 있다.

## NAT Outgoing

네트워크 모델은 pod끼리 pod IP로 통신할 수 있어야 한다고만 할 뿐, pod IP가 클러스터 밖에서도 라우팅되어야 한다고 하지는 않는다.
그리고 많은 구현이 오버레이 네트워크를 쓰는데, 이때는 바깥에서 pod IP를 바로 찾아갈 수 없다.

pod IP가 밖에서 라우팅되지 않는 환경에서 pod가 클러스터 밖 IP로 연결하면, pod가 떠 있는 노드가 SNAT로 출발지를 pod IP에서 노드 IP로 바꿔서 내보낸다.
노드 IP는 바깥 네트워크에서 라우팅되니 연결이 성립하고, 응답이 오면 노드가 다시 pod IP로 바꿔서 pod에게 넘겨준다.

Calico를 쓰면 환경에 따라 오버레이를 쓸지, pod IP를 바깥에서도 라우팅되게 할지 고를 수 있고, 특정 IP 대역에만 outgoing NAT를 거는 것도 가능하다.

## Dual Stack

IPv4와 IPv6를 섞어 쓰고 싶으면 dual-stack으로 구성하면 된다.
기능 자체는 1.21부터 기본으로 켜져 있지만, dual-stack을 지원하는 네트워크 플러그인을 쓰면서 클러스터에 IPv4와 IPv6 주소 범위를 둘 다 지정해야 한다.
이렇게 하면 모든 pod가 IPv4와 IPv6 주소를 둘 다 받고, Service는 어느 쪽 주소로 노출할지 정할 수 있다.

## 마무리

쿠버네티스는 모든 pod가 자기 IP로 NAT 없이 통신한다는 규칙까지만 정하고, 실제 연결은 CNI 플러그인에 맡긴다.
그래서 같은 쿠버네티스라도 오버레이를 쓰는지, pod IP가 밖에서 라우팅되는지는 클러스터마다 다를 수 있다.
pod가 밖으로 나갈 때 출발지가 노드 IP로 바뀌는지도 여기에 달려 있으니, 어떤 플러그인을 어떤 설정으로 쓰는지부터 확인하면 된다.

다만 모든 pod가 서로 통신할 수 있다는 건 기본으로 막아 둔 게 없다는 말이기도 해서, 격리는 network policy로 따로 정의해야 한다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 2
- [Kubernetes Docs: DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
