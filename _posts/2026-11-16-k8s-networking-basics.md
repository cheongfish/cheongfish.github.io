---
title: "[Kubernetes] Network Basics"
date: 2026-11-16 09:00:00 +0900
categories: [Kubernetes, concept]
tags: [kubernetes, Network]
excerpt: "쿠버네티스 네트워킹을 보기 전에 알아두면 좋은 네트워크 기초 개념을 정리한 글"
summary:
  - "쿠버네티스에서도 계층 구분이 계속 나오는데, Service는 L3-4에서, Ingress는 L5-7에서 동작한다."
  - "subnet 안에서는 L2로 한 번에 보내고 subnet 밖으로는 L3 라우팅이 필요한데, 대규모 환경에서는 BGP를 많이 쓴다."
  - "오버레이는 원래 패킷을 바깥 패킷으로 감싸서 underlay에 거의 의존하지 않지만, 성능이 조금 떨어지고 바깥에서 바로 주소를 찾아갈 수 없다."
  - "출발지를 바꾸면 SNAT, 목적지를 바꾸면 DNAT이고, 양 끝 장치는 중간에서 주소가 바뀐 걸 모른다."
---

Tigera에서 공개한 *Intro to Kubernetes Networking* eBook을 읽고 정리한 내용을 시리즈로 기록하려고 한다.
첫 글은 쿠버네티스 네트워킹을 보기 전에 알아두면 좋은 네트워크 기초 개념인데, 그중에서도 계층(L3-4와 L5-7의 구분), 오버레이와 캡슐화, SNAT와 DNAT는 뒤의 글에서 계속 나온다.
이미 익숙한 내용이라면 다음 글인 Network Model부터 봐도 괜찮다.

## Network Layers

네트워크로 데이터를 주고받는 과정은 보통 7개 계층(OSI 모델)으로 나눠서 설명하고, L1부터 L7까지로 줄여 부른다.
데이터는 보내고 받을 때 이 계층들을 차례로 지나가는데, 각 계층은 처리 과정의 한 부분씩만 맡는다.

요즘 엔터프라이즈나 퍼블릭 클라우드 네트워크에서는 대략 이렇게 대응된다.

- L5-7: 개발자에게 익숙한 프로토콜들 (HTTP, FTP, SSH, SSL, DNS)
- L4: TCP, UDP와 출발지/목적지 포트
- L3: IP 패킷과 IP 라우팅
- L2: Ethernet 패킷과 Ethernet 스위칭

쿠버네티스에서도 이 구분이 계속 나오는데, Service는 L3-4에서, Ingress는 L5-7에서 동작한다.

### Anatomy of a Packet

데이터를 보낼 때 각 계층은 자기가 처리하는 데 필요한 제어 정보(header)를 앞에 붙여서 다음 계층으로 넘긴다.
그래서 완성된 패킷에는 모든 계층의 정보가 들어 있지만, 각 계층은 옆 계층의 header를 이해할 필요가 없다.

```mermaid
flowchart LR
  subgraph L2["L2 + Ethernet header / footer (FCS)"]
    subgraph L3["L3 + IP header (src/dst IP)"]
      subgraph L4["L4 + TCP/UDP header (ports)"]
        D["App data"]
      end
    end
  end
```

## IP Addressing and Routing

L3에서 IP 주소가 등장하는데, 보통 여기가 개발자가 신경 쓰는 영역과 네트워크 엔지니어가 신경 쓰는 영역의 경계가 된다.
개발자는 IP 주소를 트래픽의 출발지와 목적지 정도로만 보고, L3 라우팅 아래쪽은 네트워크 엔지니어의 영역에 가깝다.

IP 주소에는 IPv4와 IPv6가 있다.

- IPv4: 32bit, `192.168.27.64`처럼 0~255 사이 숫자 4개를 점으로 이어서 쓴다. 인터넷에서 라우팅되지 않는 private 대역은 사설망 안에서 얼마든지 재사용할 수 있고, public 주소는 인터넷 전체에서 유일한데 이제는 부족한 상황이다.
- IPv6: 128bit, IPv4 주소 부족을 해결하려고 만들어졌다. 다만 도입이 느려서 엔터프라이즈나 데이터센터에선 아직 IPv4가 기본인 경우가 많다.

IP 주소 묶음은 CIDR로 표현하는데, `192.168.27.0/24`는 `192.168.27.0`부터 `192.168.27.255`까지 256개 주소를 뜻한다.
하나의 L2 네트워크 안에 있는 IP 묶음을 subnet이라고 부르고, subnet 안에서는 L2 header만으로 한 번에(single hop) 패킷을 보낼 수 있다.

반면 subnet 밖으로 보내려면 L3 라우팅이 필요하다.
라우터 역할을 하는 장비는 "이 CIDR로 가는 패킷은 다음에 어디로 보낸다"는 route를 갖고 있다.

```
10.48.0.128/26 via 10.0.0.12 dev eth0
→ 목적지가 10.48.0.128/26 이면 eth0 인터페이스로 10.0.0.12 에게 넘긴다
```

route는 관리자가 직접 넣을 수도 있고(static), 라우팅 프로토콜로 장비끼리 주고받게 할 수도 있다(dynamic).
대규모 엔터프라이즈나 데이터센터에서 많이 쓰는 프로토콜이 BGP인데, 인터넷을 움직이는 핵심 프로토콜이라 확장성이 좋고 대부분의 라우터가 지원한다.

## Overlay Network

오버레이 네트워크는 밑에 깔린 네트워크(underlay)가 오버레이에 연결된 장치들을 전혀 모르는 상태에서도 그 장치들끼리 통신할 수 있게 해준다.
방식은 여러 가지지만 공통적으로 원래 패킷(inner packet)을 바깥 패킷(outer packet)으로 감싸서 보내고, underlay는 바깥 패킷만 처리한다.
예를 들어 VXLAN은 inner packet을 UDP로 감싸서 보낸다.

```mermaid
flowchart LR
  A["Pod A"] -- "encapsulate" --> N1["Node1"]
  N1 == "underlay<br/>[Outer IP][UDP][VXLAN][Inner IP][Data]" ==> N2["Node2"]
  N2 -- "decapsulate" --> B["Pod B"]
  A -. "overlay 주소" .-> B
```

underlay 인프라에 거의 의존하지 않는다는 장점이 있지만, 단점도 두 가지 있다.

- 오버레이가 아닌 네트워크보다 성능이 조금 떨어져서, 네트워크를 많이 쓰는 워크로드라면 피하고 싶을 수 있다.
- 오버레이 위의 워크로드는 바깥 네트워크에서 바로 주소를 찾아갈 수 없어서, 오버레이로 들어오거나 나갈 때 NAT gateway나 load balancer가 필요하다.

## DNS and NAT

### DNS

패킷은 IP 주소로 흘러가지만, 사람과 애플리케이션은 IP가 바뀌어도 그대로인 이름을 쓰고 싶어 한다.
그래서 이름을 IP로 바꿔주는 DNS를 쓴다.
장치마다 DNS 서버 주소가 설정되어 있고, 앱이 도메인으로 연결하려고 하면 DNS 서버에 물어본 뒤 받은 IP로 연결을 시작한다.

### NAT

NAT(Network Address Translation)는 패킷이 NAT 장치를 지나갈 때 IP 주소를 다른 주소로 바꾸는 것이다.
출발지를 바꾸면 SNAT, 목적지를 바꾸면 DNAT라고 부른다.

- SNAT: 사설 IP 장치가 인터넷에 접속할 때, 경계 라우터가 출발지 IP를 자기 public IP로 바꿔서 내보내고 응답이 오면 다시 원래 사설 IP로 돌려준다. 오버레이 안의 장치가 밖과 통신할 때도 같은 방식을 쓴다.
- DNAT: load balancer가 들어온 연결의 목적지를 실제로 보낼 장치의 IP로 바꾼다. 응답 패킷에서는 이걸 다시 되돌린다.

어느 쪽이든 양 끝의 장치는 중간에서 주소가 바뀌는 걸 모른다.

## MTU

MTU(Maximum Transmission Unit)는 링크 하나로 보낼 수 있는 패킷의 최대 크기다.
패킷이 쪼개지는 fragmentation이 생기면 성능이 꽤 떨어지기 때문에, 보통 네트워크의 모든 링크를 같은 MTU로 맞춘다.
TCP는 경로상 가장 작은 MTU(path MTU)를 학습해서 패킷 크기를 맞추고, 앱이 보내는 데이터가 크면 여러 TCP segment로 나눠서 MTU를 넘지 않게 한다.

대부분 네트워크는 MTU가 1,500 bytes고, 9,000 bytes를 지원하는 곳도 있다.
MTU가 크면 같은 데이터를 더 적은 패킷으로 보내니 Linux 네트워크 스택의 CPU 사용량이 줄어든다.
다만 이 오버헤드 일부를 NIC 하드웨어가 대신 처리하기도 해서 차이는 장비마다 다르다.

## 마무리

여기 나온 개념을 전부 외울 필요는 없고, 계층과 오버레이, NAT만 구분할 수 있으면 뒤의 글을 읽는 데 큰 무리가 없다.
셋은 서로 이어져 있어서, 오버레이 안의 장치가 밖과 통신할 때는 NAT가 함께 나온다.
이때 양 끝의 장치는 중간에서 주소가 바뀐 걸 모르는데, Services 글에서 backend pod가 외부 client의 IP를 보지 못하는 문제도 여기서 나온다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 1
