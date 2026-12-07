---
title: "[K8s Networking] eBPF"
categories: [kubernetes, concept]
tags: [kubernetes, networking, ebpf, calico]
excerpt: "eBPF가 무엇이고 어떤 hook이 있는지, Calico eBPF dataplane이 표준 Linux dataplane과 어떻게 다른지 정리한 글"
---

이번 글에선 eBPF가 무엇인지, 그리고 Calico가 eBPF로 쿠버네티스 네트워킹을 어떻게 처리하는지 정리했다.
Service, source IP 이야기가 다시 나오니 Services 글을 먼저 보고 오면 이해하기 쉽다.

## What is eBPF?

eBPF는 Linux 커널 안에 들어 있는 virtual machine이다.
작은 프로그램을 커널에 올려서 hook에 붙여두면, 어떤 이벤트가 일어날 때마다 그 프로그램이 실행된다.
이걸로 커널 동작을 (때로는 꽤 크게) 바꿀 수 있다.

커널에 프로그램을 올리는 건 위험할 수 있어서, 커널은 모든 프로그램을 아주 엄격한 정적 검사기(verifier)에 통과시킨다.
verifier는 프로그램이 허용된 메모리만 건드리는지, 빨리 끝나는지를 확인해서 일종의 sandbox를 만든다.

## Why is it called eBPF?

eBPF는 extended Berkeley Packet Filter의 줄임말이다.
원래 Berkeley Packet Filter는 패킷 필터링용으로 만든 좀 더 특수한 virtual machine이었고, tcpdump 같은 도구가 userspace로 보낼 패킷을 고를 때 이 "classic" BPF를 쓴다.
eBPF는 이걸 커널 안에서 범용으로 쓸 수 있게 크게 확장한 것이라, 이름은 그대로지만 패킷 필터링 말고도 할 수 있는 일이 훨씬 많다.

## Types of eBPF Program

eBPF 프로그램을 붙일 수 있는 hook은 여러 종류가 있고, 어떤 hook에 붙느냐에 따라 할 수 있는 일이 크게 달라진다.

### Tracing

커널 함수의 상당 부분에 붙는다. 통계를 모으거나 커널을 깊이 디버깅할 때 쓰고, 대부분은 읽기만 가능하다.
Calico 팀은 개발 중에 커널이 왜 패킷을 버렸는지 같은 걸 찾을 때 쓴다고 한다.

### Traffic Control (tc)

네트워크 장치의 들어오는 쪽과 나가는 쪽에 붙어서 패킷마다 한 번씩 실행되는데, 패킷을 고치거나 늘리거나 버리거나 다른 인터페이스로 넘길 수 있다.
Calico eBPF dataplane이 이 hook을 기반으로 service load balancing, network policy, 이미 맺어진 연결의 fast-path를 구현한다.

### XDP (eXpress Data Path)

장치마다 들어오는 쪽 hook이 있고, 커널이 패킷용 socket buffer를 만들기도 전에 실행되어서 성능이 아주 좋다.
DoS 방어나 ingress load balancing(Facebook Katran)에 쓰이는데, 성능을 제대로 내려면 NIC 드라이버 지원이 필요하고 pod 네트워킹과는 잘 맞지 않는다.

### Socket

socket 동작에 붙어서, 새로 만든 socket의 목적지 IP를 바꾸거나 특정 출발지 IP로 bind하게 만든다.
Calico는 이걸로 service load balancing을 연결 시점에 처리해서, 패킷 처리 경로에서 DNAT를 없앤다.

### Security

seccomp hook처럼 syscall을 세밀하게 통제하는 hook도 있다.

### Helper Functions

커널은 hook마다 쓸 수 있는 기능을 helper function으로 열어준다.
예를 들어 tc hook에는 패킷 크기를 바꾸는 helper가 있지만 tracing hook에는 없다.
eBPF를 다룰 때 까다로운 부분도 여기서 나온다.
커널 버전마다 지원하는 helper가 달라서, 필요한 helper가 없으면 어떤 기능은 아예 구현하지 못한다.

## BPF Maps

eBPF 프로그램은 BPF map이라는 저장소를 쓰는데, 오래 유지해야 하는 데이터를 저장해두거나, BPF 프로그램과 userspace 프로그램이 서로 데이터를 주고받을 때 쓴다.

Calico는 map에 활성 연결을 기록하고, BPF 프로그램이 쓸 policy와 service NAT 정보를 넣어둔다.
map 접근은 비용이 꽤 들어서, 이미 맺어진 연결에서는 패킷마다 map 조회를 한 번만 하도록 만들었다고 한다.
map 내용은 커널과 같이 제공되는 `bpftool`로 들여다볼 수 있다.

## Calico eBPF Dataplane

Calico eBPF dataplane은 iptables 기반인 표준 Linux dataplane의 대안이다.
표준 dataplane은 kube-proxy나 기존 iptables 규칙과 같이 돌아가는 **호환성**에 초점을 두고, eBPF dataplane은 **성능과 지연**, 그리고 표준 dataplane에서는 할 수 없는 기능에 초점을 둔다.
eBPF dataplane은 kube-proxy를 eBPF 구현으로 대체하고, 클러스터 밖에서 NodePort로 들어온 트래픽의 source IP도 그대로 지켜준다.
덕분에 그 경로에서는 서버 로그와 network policy가 실제 client IP를 보게 된다.

원문의 비교표에서 차이가 나는 항목만 추려보면 이렇다.

| 항목 | Standard Linux | eBPF |
|---|---|---|
| Throughput | 10GBit+ 기준 설계 | 40GBit+ 기준 설계 |
| 외부 source IP 유지 | `externalTrafficPolicy: Local`일 때만 | 유지 |
| Direct Server Return | 미지원 | 지원 (하부 네트워크가 호환되어야 함) |
| Policy rules / selectors | iptables 규칙 / IP set | BPF 명령어 / BPF map |
| Kubernetes services | kube-proxy (iptables, IPVS) | BPF 프로그램과 map |
| IPIP | 지원 | 지원하지만 커널 한계로 성능 이점 없음 |

### Architecture

Calico는 각 Calico 인터페이스와 데이터, 터널 인터페이스의 tc hook에 eBPF 프로그램을 붙인다.
워크로드 패킷을 일찍 잡아서 iptables 같은 커널의 일반 처리 과정을 건너뛰는 fast-path로 보내는 구조다.

load balancing과 패킷 파싱 로직은 미리 컴파일되어 있고, NAT 정보는 BPF map에 들어 있다.
map 하나에는 service 메타데이터가 있어서 `externalTrafficPolicy`나 sticky service를 처리하고, 다른 map 하나에는 backend pod IP가 있다.
정책은 최적화된 eBPF bytecode로 바뀌고, selector가 고른 IP 집합은 BPF map에 저장된다.

service 연결은 socket hook에서 한 번 더 최적화한다.
프로그램이 service에 연결하려고 하면 Calico가 그 시도를 가로채서 socket이 backend pod IP로 바로 연결되게 바꾸기 때문에, service 연결에서 NAT 오버헤드가 아예 없어진다.

```
 eth0 / tunnel [tc hook] ─┐
                          ├─▶ BPF programs ⇄ BPF maps (NAT, conntrack, policy)
 cali* [tc hook] ─────────┘
 pod ── connect(service IP) ──[socket hook]──▶ backend pod IP로 바로 연결
```

다시 한번 정리하자면, eBPF는 커널 안의 virtual machine이고 verifier 덕분에 안전하게 커널 동작을 바꿀 수 있다.
Calico eBPF dataplane은 tc hook으로 fast-path를, socket hook으로 연결 시점 load balancing을 구현해서 kube-proxy를 대체하고 외부 source IP도 지켜준다.
다만 표준 dataplane에만 있는 장점도 있어서, 호환성과 성능 중 무엇이 중요한지 보고 고르면 된다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 7
