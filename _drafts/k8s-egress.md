---
title: "[K8s Networking] Egress"
categories: [kubernetes, concept]
tags: [kubernetes, networking, egress]
excerpt: "pod에서 클러스터 밖으로 나가는 트래픽을 제한하는 방법과 NAT outgoing, egress gateway를 정리한 글"
---

이번 글에선 pod에서 클러스터 밖으로 나가는 트래픽(egress)을 어떻게 다루는지 정리했다.
network policy와 SNAT가 계속 나오니 Network Policy 글과 Network Model 글의 NAT Outgoing 부분을 먼저 보고 오는 것을 추천한다.

## What is Kubernetes Egress?

여기서 egress는 pod에서 클러스터 밖의 무언가로 나가는 연결을 말한다.

들어오는 트래픽에는 Ingress 리소스가 있지만, 쿠버네티스에 Egress 리소스는 없다.
egress 트래픽을 네트워크 수준에서 어떻게 다룰지는 클러스터가 쓰는 네트워크 구현(CNI 플러그인)이 정하고, service mesh를 쓰면 그 위에 동작이 더해진다.

egress에서 알아둘 부분은 세 가지다.

- egress 트래픽 제한
- outgoing NAT 동작
- egress gateway

## Restricting Egress Traffic

클러스터에서 밖으로 나가는 연결을 제한하는 건 흔한 보안 요구사항이자 모범 사례다.
보통은 마이크로서비스마다 network policy로 egress 규칙을 정하고, default deny 정책으로 명시적으로 허용하기 전까지는 나가는 연결을 막아둔다.

쿠버네티스 network policy로 특정 외부 리소스만 허용하려고 하면, 외부 리소스를 IP 주소나 IP 대역으로만 적어야 한다는 한계가 있다.
외부 리소스의 IP가 바뀌면 그 IP를 쓴 정책을 전부 고쳐야 한다.
Calico Network Set을 쓰거나, Calico Enterprise의 도메인 이름 규칙을 쓰면 이 문제를 피할 수 있다.

service mesh에서도 pod마다 접근할 외부 서비스를 정해둘 수 있는데, Istio라면 Calico를 연동해서 mesh 계층에서 L5-7 규칙까지 포함한 network policy를 적용하는 방법도 있다.

경계 방화벽으로도 특정 외부 IP 대역이나 서비스로만 나가게 할 수 있다.
다만 경계 방화벽은 보통 pod를 하나하나 구분하지 못해서 클러스터의 모든 pod에 같은 규칙이 적용된다.
방어를 한 겹 더하는 의미는 있지만 network policy를 대신할 수는 없다.

## NAT Outgoing

pod IP가 클러스터 밖에서 라우팅되지 않는 경우(예를 들어 pod 네트워크가 오버레이인 경우), pod가 밖의 서비스에 연결하려면 NAT가 필요하다.

pod가 클러스터 밖 IP로 연결하면, pod가 떠 있는 노드가 SNAT로 라우팅되지 않는 출발지 IP를 노드 IP로 바꿔서 내보낸다.
응답이 오면 노드가 다시 원래 pod IP로 돌려주기 때문에, pod도 외부 서비스도 중간에 주소가 바뀌는 걸 모른다.

대부분 클러스터는 이 NAT 동작을 클러스터 전체에 한 번에 정해두는데, Calico는 IP pool 단위로 더 잘게 정할 수 있다.
"라우팅되지 않는 범위"를 단순히 클러스터 안과 밖으로 나누는 것보다 촘촘하게 정하는 셈이라, 일부 엔터프라이즈 환경에서 쓸모가 있다.

## Egress Gateways

나가는 연결을 전부 하나 이상의 egress gateway로 보내는 방법도 있다.
gateway가 SNAT를 하기 때문에 외부 서비스 입장에서는 연결이 gateway에서 온 것으로 보인다.

주로 보안을 위해 쓰는데, gateway가 직접 어떤 연결을 허용할지 정하기도 하고 경계 방화벽 같은 외부 장비와 같이 쓰기도 한다.
예를 들어 방화벽은 계속 바뀌는 pod IP를 이해하지 못하지만, 잘 알려진 gateway IP라면 규칙을 걸 수 있다.

```
 ns: finance ──▶ [EGW 10.10.10.1] ──▶ 방화벽: 10.10.10.1 → DB 허용
 ns: web     ──▶ [EGW 10.10.10.2] ──▶ 방화벽: 10.10.10.2 → Internet 허용
```

egress gateway는 쿠버네티스 자체 개념이 아니라 일부 네트워크 구현과 service mesh가 제공하는 기능이다.
Calico Enterprise는 egress gateway에 더해 namespace(또는 개별 pod)를 특정 gateway에 연결하는 기능을 제공해서, 방화벽이 pod IP를 몰라도 namespace 단위로 통제하게 해준다.

egress gateway 대신 Calico로 namespace, 노드, 또는 pod 단위로 pod IP 대역을 정해두는 방법도 있다.
outgoing NAT가 필요 없는 환경이라면 방화벽이 들어오는 트래픽과 나가는 트래픽 모두에서 쿠버네티스와 아주 단순하게 연동된다.
다만 namespace마다 IP 대역을 나눠줄 만큼 주소 공간이 넉넉해야 해서, 대규모 환경에서는 IP 대역이 모자랄 수 있고 그럴 땐 egress gateway가 더 낫다.

다시 한번 정리하자면, 쿠버네티스에는 Egress 리소스가 없어서 egress 동작은 CNI와 service mesh가 정한다.
나가는 트래픽은 network policy의 egress 규칙과 default deny로 제한하고, 외부 IP가 자주 바뀌면 Network Set이나 도메인 규칙을 쓴다.
외부 방화벽과 연동해야 한다면 고정 IP를 주는 egress gateway를 고려하면 된다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 6
