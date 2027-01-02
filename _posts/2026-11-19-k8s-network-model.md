---
title: "[Kubernetes] Network Model"
date: 2026-11-19 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network, cni]
redirect_from:
  - /k8s-networking-basics/
excerpt: "쿠버네티스 네트워크 모델과 이를 구현하는 CNI부터 노드 사이의 라우팅과 오버레이, 클러스터 DNS, NAT outgoing까지 정리한 글"
summary:
  - "모든 pod는 자기 IP를 갖고, 클러스터 안의 다른 pod와 NAT 없이 pod IP로 통신한다."
  - "실제 연결은 CNI 플러그인이 맡는데, 주로 pod를 네트워크에 붙이는 network plugin과 pod IP를 할당하는 IPAM plugin을 쓴다."
  - "Service는 L3-4에서, Ingress는 L5-7에서 동작하고, 출발지를 바꾸면 SNAT, 목적지를 바꾸면 DNAT다."
  - "namespace `bar`의 service `foo`는 같은 namespace에서는 `foo`로, 다른 namespace에서는 `foo.bar`로 찾는다."
  - "pod IP가 밖에서 라우팅되지 않는 환경에서는 pod가 바깥으로 보내는 연결을 노드가 이어 준다."
---

## 클러스터 밖에서는 찾아갈 수 없는 pod IP

쿠버네티스에서는 pod가 다른 노드에 있는 pod와도 NAT 없이 pod IP로 통신한다.
이 규칙은 쿠버네티스의 네트워크 모델이 정하고, 실제 연결은 CNI 플러그인이 맡는다.
Tigera에서 공개한 *Intro to Kubernetes Networking* eBook을 읽고 정리한 내용인데, 계층, 오버레이, NAT는 뒤의 네트워킹 글에서도 계속 나와서 여기서 함께 정리한다.

그런데 pod IP는 pod가 새로 만들어질 때마다 바뀌고, 클러스터 밖에서는 찾아갈 수 없는 주소인 경우도 많다.
그래도 pod는 다른 pod를 찾아가고, 바깥에 연결한 뒤 응답까지 돌려받는다.

## Kubernetes Network Model

쿠버네티스 네트워크 모델은 네 가지를 정해두고 있다.

- 모든 pod는 자기 IP를 하나씩 갖는다.
- pod 안의 컨테이너들은 pod IP를 같이 쓰고, 서로 자유롭게 통신한다.
- pod는 클러스터 안의 다른 모든 pod와 pod IP로 통신할 수 있다(NAT 없이, 중간에서 주소를 바꾸지 않고).
- 격리(어떤 pod가 누구와 통신할 수 있는지)는 network policy로 정의한다.

결과적으로 pod는 VM이나 호스트처럼(각자 고유 IP), pod 안의 컨테이너는 그 VM 안에서 도는 프로세스처럼(같은 network namespace, 같은 IP) 다룰 수 있다.
그래서 VM에서 돌던 애플리케이션을 쿠버네티스로 옮기기가 쉬워진다.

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

격리를 네트워크 구조가 아니라 정책으로 정의하기 때문에 네트워크 자체는 단순하게 유지되고, 이런 형태를 flat network라고 부르기도 한다.
격리를 담당하는 정책은 Network Policy & Egress 글에서 따로 정리한다.

## CNI와 노드 사이의 통신

쿠버네티스는 이 네트워크 모델을 직접 구현하지 않아서, CNI(Container Network Interface) API로 붙는 플러그인이 필요하다.
예전에는 아주 기본적인 연결만 제공하는 kubenet이 들어 있었지만 1.24에서 제거됐다.
CNI 플러그인은 종류가 많은데, 그중 주로 쓰이는 건 pod를 네트워크에 연결하는 network plugin과 pod IP를 할당하는 IPAM(IP Address Management) plugin이다.

pod가 하나 만들어질 때 두 플러그인은 이 순서로 불린다.

```
1. 컨테이너 런타임이 pod의 network namespace를 만든다
2. 컨테이너 런타임이 network plugin을 부른다           ADD
3. network plugin이 IPAM plugin에 IP를 요청한다        → 10.244.1.5
4. network plugin이 pod에 IP를 붙이고 노드와 연결한다
```

pod가 없어질 때는 반대로 `DEL`을 불러서 연결을 지우고 IP를 돌려준다.
pod가 `ContainerCreating`에서 멈춰 있고 이벤트에 network plugin 오류가 보인다면 앱이 아니라 이 과정에서 막힌 것이다.

Calico는 두 가지를 다 제공하고, AWS, Azure, Google의 network CNI나 host-local IPAM과 같이 쓸 수도 있어서 환경에 맞게 조합을 골라 쓰면 된다.
IPv4와 IPv6를 섞어 쓰는 dual-stack도 이를 지원하는 플러그인이 있어야 한다.

노드가 다른 pod끼리 통신하려면 패킷이 노드 사이를 건너야 하는데, 여기에 IP 라우팅이나 오버레이 네트워크가 쓰인다.

### 네트워크 계층과 IP Routing

네트워크로 데이터를 주고받는 과정은 보통 7개 계층(OSI 모델)으로 나눠서 설명한다.
요즘 엔터프라이즈나 퍼블릭 클라우드 네트워크에서는 대략 이렇게 대응된다.

- L5-7: 개발자에게 익숙한 프로토콜들 (HTTP, FTP, SSH, SSL, DNS)
- L4: TCP, UDP와 출발지/목적지 포트
- L3: IP 패킷과 IP 라우팅
- L2: Ethernet 패킷과 Ethernet 스위칭

쿠버네티스에서도 이 구분이 계속 나오는데, Service는 L3-4에서, Ingress는 L5-7에서 동작한다.
노드 사이로 패킷을 보내는 일은 이 중 L3의 IP 라우팅이 맡는다.

IP 주소 묶음은 CIDR로 표현하는데, `192.168.27.0/24`는 `192.168.27.0`부터 `192.168.27.255`까지 256개 주소를 뜻한다.
하나의 L2 네트워크 안에 있는 IP 묶음을 subnet이라고 부르고, subnet 안에서는 L2 header만으로 한 번에 패킷을 보낼 수 있다.
반면 subnet 밖으로 보내려면 "이 CIDR로 가는 패킷은 다음에 어디로 보낸다"는 route가 필요하다.

route는 관리자가 직접 넣을 수도 있고, 라우팅 프로토콜로 장비끼리 주고받게 할 수도 있다.
대규모 엔터프라이즈나 데이터센터에서 많이 쓰는 프로토콜이 BGP다.

### Overlay Network

오버레이 네트워크는 밑에 깔린 네트워크(underlay)가 오버레이에 연결된 장치들을 전혀 모르는 상태에서도 그 장치들끼리 통신할 수 있게 해준다.
방식은 여러 가지지만 공통적으로 원래 패킷(inner packet)을 바깥 패킷(outer packet)으로 감싸서 보내고, underlay는 바깥 패킷만 처리한다.

```mermaid
flowchart LR
  A["Pod A"] -- "encapsulate" --> N1["Node1"]
  N1 == "underlay<br/>[Outer IP][UDP][VXLAN][Inner IP][Data]" ==> N2["Node2"]
  N2 -- "decapsulate" --> B["Pod B"]
  A -. "overlay 주소" .-> B
```

underlay 인프라에 거의 의존하지 않는다는 장점이 있지만, 오버레이가 아닌 네트워크보다 성능이 조금 떨어진다.
또 바깥 네트워크에서 바로 주소를 찾아갈 수 없어서, 오버레이로 들어오거나 나갈 때 NAT gateway나 load balancer가 필요하다.

감싸는 만큼 패킷이 커지는 것도 신경 써야 한다.
VXLAN으로 묶은 노드 사이의 패킷을 잡아 보면 안쪽 52바이트가 바깥에서는 102바이트로, 50바이트 커져 있다.
노드 사이 링크가 한 번에 보낼 수 있는 최대 크기(MTU)가 1500이라면 pod가 쓸 수 있는 크기는 1500 - 50 = 1450이 된다.
1450바이트 패킷은 다른 노드의 pod까지 도착하지만, 1바이트만 커도 나가지 못한다.

Calico는 이 값을 자동으로 맞춰 주지만, 직접 정했거나 중간에 VPN처럼 MTU가 더 작은 구간이 있으면 어긋날 수 있다.
그러면 작은 요청은 잘 되는데 큰 응답에서만 멈추는 증상이 나온다.
이럴 때는 `ping -M do -s 1422`처럼 쪼개지 말라고 표시한 패킷으로 어느 크기까지 지나가는지 확인해 본다(헤더 28바이트를 더하면 1450이다).

### 오버레이와 라우팅의 선택 기준

노드 사이의 네트워크에 pod로 가는 길을 알려 줄 수 있으면 오버레이 없이 라우팅하고, 그럴 수 없으면 오버레이를 쓴다.

- 라우팅: 사내 데이터센터처럼 라우터와 BGP로 경로를 주고받을 수 있거나, 클라우드의 CNI가 VPC 주소를 pod에 바로 주는 환경에 맞다. 바깥에서 pod IP로 바로 접근해야 할 때도 이쪽이다.
- 오버레이: 네트워크 장비를 건드릴 수 없거나, pod에 줄 만큼 사내 IP나 VPC 주소가 넉넉하지 않을 때 맞다.

둘을 섞을 수도 있다.
Calico의 `CrossSubnet` 설정은 같은 subnet 안에서는 감싸지 않고 바로 보내고, subnet을 넘어갈 때만 감싼다.

## Kubernetes DNS

pod IP는 pod가 새로 만들어질 때마다 바뀌기 때문에, 보통은 IP 대신 이름으로 상대를 찾는다.
클러스터마다 DNS 서비스가 있고, 모든 pod와 service를 DNS로 찾을 수 있다.

```
Service : my-svc.my-namespace.svc.cluster-domain.example
Pod     : pod-ip-address.my-namespace.pod.cluster-domain.example
```

DNS 서비스 자체도 쿠버네티스 Service로 만들어져 있고, 뒤에서 DNS 서버 pod(보통 CoreDNS)가 다른 pod처럼 스케줄되어 돈다.
pod는 이 DNS 서비스를 쓰도록 설정되는데, search list에 자기 namespace와 클러스터 기본 도메인이 들어 있다.
그래서 namespace `bar`에 `foo`라는 service가 있으면, 같은 namespace의 pod는 `foo`로, 다른 namespace의 pod는 `foo.bar`로 부를 수 있다.

namespace `bar`에 있는 pod의 `/etc/resolv.conf`는 보통 이렇게 생겼다.

```
nameserver 10.96.0.10
search bar.svc.cluster.local svc.cluster.local cluster.local
options ndots:5
```

`foo`를 찾으면 search에 있는 도메인을 앞에서부터 붙여 보다가 `foo.bar.svc.cluster.local`에서 답을 얻는다.
`ndots:5`는 이름에 점이 5개보다 적으면 이 도메인들을 먼저 붙여 보라는 설정이다.

그래서 바깥 이름을 찾을 때는 필요 없는 조회가 생긴다.
`example.com`에는 점이 하나뿐이라, 도메인 세 개를 차례로 붙여 실패한 뒤에야 네 번째에서 원래 이름을 찾는다.
외부 API를 자주 부르는 앱에서 DNS 조회가 많다면 `example.com.`처럼 끝에 점을 붙인다. 그러면 붙여 보는 과정 없이 한 번에 찾는다.
다만 이 이름을 그대로 HTTP 요청에 쓰면 서버나 인증서 확인에서 문제가 될 수 있어서, 코드를 바꾸기 어렵다면 pod의 `dnsConfig`에서 `ndots`를 줄이는 방법도 있다.

## NAT Outgoing

네트워크 모델은 pod끼리 pod IP로 통신할 수 있어야 한다고만 할 뿐, pod IP가 클러스터 밖에서도 라우팅되어야 한다고 하지는 않는다.
그리고 많은 구현이 오버레이 네트워크를 쓰는데, 이때는 바깥에서 pod IP를 바로 찾아갈 수 없다.
그래서 이런 환경에서 pod가 바깥과 통신하려면 NAT가 필요하다.

NAT(Network Address Translation)는 패킷이 NAT 장치를 지나갈 때 IP 주소를 다른 주소로 바꾸는 것이다.

- SNAT: 출발지를 바꾼다. 사설 IP 장치가 인터넷에 접속할 때, 경계 라우터가 출발지 IP를 자기 public IP로 바꿔서 내보내고 응답이 오면 다시 원래 사설 IP로 돌려준다.
- DNAT: 목적지를 바꾼다. load balancer가 들어온 연결의 목적지를 실제로 보낼 장치의 IP로 바꾸고, 응답 패킷에서는 이걸 다시 되돌린다.

어느 쪽이든 양 끝의 장치는 중간에서 주소가 바뀌는 걸 모른다.

바깥에서 찾아갈 수 없는 pod IP로 클러스터 밖에 연결하면, pod가 떠 있는 노드가 SNAT로 출발지를 pod IP에서 노드 IP로 바꿔서 내보낸다.
노드 IP는 바깥 네트워크에서 라우팅되니 연결이 성립하고, 응답이 오면 노드가 다시 pod IP로 바꿔서 pod에게 넘겨준다.

```
pod가 보낸 패킷       10.244.1.5   → 203.0.113.10
노드를 나간 패킷      192.168.0.11 → 203.0.113.10   출발지를 노드 IP로
돌아온 응답           203.0.113.10 → 192.168.0.11
pod가 받은 응답       203.0.113.10 → 10.244.1.5     목적지를 다시 pod IP로
```

그래서 바깥 서버의 접속 로그에는 pod IP가 아니라 노드 IP가 남는다.
같은 노드에 있는 pod는 모두 같은 주소로 보이니, 바깥 방화벽에서 특정 앱만 허용하려고 해도 구분할 수 없다.
이 문제는 [Egress Gateway](/k8s-network-policy/#egress-gateways)처럼 나가는 주소를 따로 정해 주는 방법으로 푼다.

대부분 클러스터는 이 NAT 동작을 클러스터 전체에 한 번에 정해둔다.
반면 Calico는 IP pool 단위로 더 잘게 정할 수 있고, 환경에 따라 pod IP를 바깥에서도 라우팅되게 할 수도 있다.

## 마무리

쿠버네티스는 모든 pod가 자기 IP로 NAT 없이 통신한다는 규칙까지만 정하고, 실제 연결은 CNI 플러그인에 맡긴다.
그래서 같은 쿠버네티스라도 오버레이를 쓰는지, pod IP가 밖에서 라우팅되는지는 클러스터마다 다를 수 있다.
pod가 밖으로 나갈 때 출발지가 노드 IP로 바뀌는지도 여기에 달려 있으니, 어떤 플러그인을 어떤 설정으로 쓰는지부터 확인하면 된다.

다만 모든 pod가 서로 통신할 수 있다는 건 기본으로 막아 둔 게 없다는 말이기도 해서, 격리는 network policy로 따로 정의해야 한다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 1, 2
- [Kubernetes Docs: DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [CNI Specification](https://github.com/containernetworking/cni/blob/main/SPEC.md)
- [Calico Docs: Determine best networking option](https://docs.tigera.io/calico/latest/networking/determine-best-networking)
- [Calico Docs: Configure MTU](https://docs.tigera.io/calico/latest/networking/configuring/mtu)
- [Calico Docs: Overlay networking](https://docs.tigera.io/calico/latest/networking/configuring/vxlan-ipip)
