---
title: "[K8s Networking] Ingress"
categories: [kubernetes, concept]
tags: [kubernetes, networking, ingress]
excerpt: "쿠버네티스 Ingress가 Service와 어떻게 다른지, in-cluster와 external ingress의 차이를 정리한 글"
---

이번 글에선 쿠버네티스 Ingress가 무엇이고, Service와 어떻게 다르며, 어떤 구현 방식이 있는지 정리했다.
Ingress는 Service 위에서 동작하기 때문에 Services 글을 먼저 보고 오는 것을 추천한다.

## What is Kubernetes Ingress?

Ingress는 Service 위에서 애플리케이션 계층의 load balancing을 제공한다.
특정 도메인이나 URL로 들어온 HTTP, HTTPS 요청을 쿠버네티스 service로 연결해주고, service로 보내기 전에 SSL/TLS를 종료할 수도 있다.

실제 동작은 어떤 **Ingress Controller**를 쓰느냐에 따라 다르다.
Ingress Controller는 Ingress 리소스를 지켜보다가, 원하는 load balancing 동작에 맞게 ingress load balancer를 만들고 설정한다.

Service가 네트워크 계층(L3-4)에서 처리되는 것과 달리, ingress load balancer는 애플리케이션 계층(L5-7)에서 동작한다.
들어온 연결을 load balancer에서 끝내고(terminate) 개별 HTTP, HTTPS 요청을 들여다본 뒤, load balancer에서 backend pod로 **별도의 연결**을 맺어서 보낸다.

```
 client ══conn1══▶ [Ingress LB (L7)] ══conn2══▶ service ─▶ backend pods
   shop.example.com/cart ─▶ cart service
   shop.example.com/pay  ─▶ payment service
```

그래서 backend pod에 건 network policy는 "load balancer에서 온 연결만 허용"까지는 할 수 있지만, 원래 client를 기준으로 제한할 수는 없다.

## Why use Kubernetes Ingress?

Service만으로도 클러스터 밖에서 접근은 되는데, 그래도 Ingress를 쓰는 건 주로 HTTP, HTTPS 서비스 여러 개를 외부 IP 하나로 노출하고 싶을 때다.
URL path나 도메인별로 다른 서비스로 보낼 수 있어서, 서비스마다 외부 IP를 따로 주는 것보다 client 쪽 설정이 훨씬 단순해진다.

반대로 애플리케이션이 앞단의 "front end" 마이크로서비스 하나로만 노출된다면 Service만으로 충분할 가능성이 크다.
구조도 단순하고, network policy로 특정 client만 허용하기도 쉽다.
이 경우엔 front end 마이크로서비스가 사실상 Ingress 역할을 하고 있는 셈이다.

## Types of Ingress Solutions

Ingress 구현은 load balancing을 어디서 하느냐에 따라 나뉜다.

- In-cluster ingress: 클러스터 안의 pod가 ingress load balancing을 한다.
- External ingress: 클러스터 밖의 어플라이언스나 클라우드 기능이 ingress load balancing을 한다.

### In-cluster Ingress

클러스터 안의 pod에서 소프트웨어 load balancer를 돌리는 방식으로, NGINX ingress controller가 대표적이다.
쿠버네티스가 허용하는 한계까지 수평 확장되고, load balancing 알고리즘이나 보안 옵션 같은 요구에 맞는 controller를 골라 쓰면 된다는 게 장점이다.

ingress pod까지 트래픽을 가져오려면 ingress pod 자체를 쿠버네티스 service로 노출하면 된다.
흔한 방식은 외부 NLB나 service IP 광고에 `externalTrafficPolicy:local`을 같이 쓰는 것인데, hop이 줄고 client source IP가 유지되어서 ingress pod 쪽에 특정 client만 허용하는 network policy를 걸 수 있다.

```
 client ──▶ NLB ── Local: ingress pod 있는 노드로만 ──▶ [ingress pod]
                                         src = client IP 유지
 [ingress pod] ──새 연결──▶ backend pod   (src = ingress pod)
```

### External Ingress

클러스터 밖의 application load balancer(ALB)를 쓰는 방식이다.
대부분의 클라우드 제공자는 자기 ALB를 자동으로 만들고 관리해주는 ingress controller를 제공한다.
운영 부담을 클라우드가 가져간다는 게 장점이고, in-cluster 방식보다 기능 선택지가 적을 수 있고 노출할 수 있는 service 수가 클라우드별 한도에 묶인다는 게 단점이다.

대부분 ALB는 기본적으로 해당 service의 node port를 거쳐서 backend pod로 트래픽을 보낸다.
일부 클라우드는 node port나 kube-proxy를 거치지 않고 backend pod로 바로 보내는 모드도 지원하는데, node port가 다른 노드의 pod로 보내면서 생기는 두 번째 hop이 사라진다.
다만 backend pod가 수백 개 단위로 많아지면 ALB가 대상으로 삼을 수 있는 IP 수 한도를 넘을 수 있고, 이런 규모라면 in-cluster 방식이 더 잘 맞는다.

```
 via node port : client ═▶ [ALB] ═▶ Node A:NodePort ─▶ pod (Node B)
 direct to pod : client ═▶ [ALB] ══════════════════▶ pod
```

다시 한번 정리하자면, Ingress는 Service(L3-4) 위에서 L5-7 load balancing을 하고, 연결을 load balancer에서 끝내기 때문에 backend pod는 원래 client가 아니라 load balancer를 보게 된다.
여러 HTTP 서비스를 IP 하나로 묶고 싶을 때 쓰고, 운영 부담과 확장성을 보고 in-cluster와 external 중에 고르면 된다.

---

# Reference

- Tigera, *Intro to Kubernetes Networking* (eBook), Chapter 5
- [Kubernetes Docs: Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
