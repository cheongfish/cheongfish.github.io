---
title: "[SW Architecture] API Gateway와 Circuit Breaker"
date: 2027-01-01 21:14:07 +0900
categories: [sa-pattern, study]
tags: [software-architecture, api-gateway, circuit-breaker, bff, resilience]
excerpt: "요청을 한곳으로 모으는 게이트웨이와, 뒤쪽 장애가 그곳까지 번지지 않게 끊는 회로"
summary:
  - "API Gateway는 클라이언트의 요청을 한곳에서 받아 알맞은 서비스로 보내고 공통 기능을 처리한다."
  - "게이트웨이에는 공통 관심사만 두고 비즈니스 로직은 각 서비스에 둔다."
  - "Circuit Breaker는 호출하는 쪽에서 실패하는 호출을 끊어 장애가 번지는 것을 막는다."
  - "재시도, 타임아웃, 회로의 범위를 잘못 잡으면 보호 장치가 장애를 키운다."
header:
  teaser: /assets/images/posts/software-architecture/course-thumbnail.png
---

## 추천 API 하나에 멈춘 메인 페이지

쇼핑몰에서 추천 상품을 보여 주는 작은 API가 과부하로 다운됐다. 추천 영역만 비고 나머지는 떠야 할 것 같은데 메인 페이지까지 함께 멈춘다. (가상 사례)

모든 요청이 지나가는 게이트웨이가 추천 API의 응답을 기다리느라 스레드를 다 써 버렸기 때문이다. 이렇게 장애가 번지는 현상을 연쇄 장애(Cascading Failure)라고 한다.

요청을 한곳으로 모으면 편해지는 만큼 그곳이 막혔을 때의 피해도 커진다. 그래서 차단 장치를 넣는데, 이번에는 이메일 서버 하나가 죽자 메인 페이지가 차단되거나, 버튼 한 번에 장애 난 서버로 요청이 아홉 번 몰리는 일이 생긴다.

## API Gateway의 역할과 배치

[서비스를 나누면](/sa-distributed-styles/) 회원, 주문, 결제 API가 따로 생긴다. 클라이언트가 이들을 직접 부르면 모든 주소를 알아야 하고, 모든 API가 외부에 노출되며, 인증과 로깅도 API마다 중복된다.
API Gateway는 앞단에서 요청을 모두 받아 이 문제를 한곳으로 모은다.

맡는 일은 다섯 가지로 나뉜다.

- 라우팅: `/api/orders` 요청을 주문 서비스로 보내고 내부 주소를 숨긴다.
- 인증·인가: JWT나 OAuth 토큰을 검증한다.
- 변환: 외부의 HTTP 요청을 내부의 gRPC로 바꾸거나 응답 포맷을 맞춘다.
- 공통 정책: Rate Limiting, IP 차단, CORS를 적용한다.
- 관측성: 접근 로그를 모으고 Trace ID를 발급한다. 그래서 장애가 났을 때 가장 먼저 확인할 지점이 된다.

토큰 검증을 게이트웨이에 모아도 서비스의 권한 검사까지 없앨 수는 없다. "이 주문이 이 사용자의 것인가"는 주문 서비스만 답할 수 있기 때문이다. [OWASP 문서](https://cheatsheetseries.owasp.org/cheatsheets/Microservices_Security_Cheat_Sheet.html)도 각 서비스가 접근 권한을 직접 확인해야 한다고 설명한다.

### Single Shared, BFF, Hierarchical 배치

처음에는 모든 팀이 게이트웨이 하나를 공유하는 Single Shared로 충분하다. 하지만 팀이 늘면 설정이 충돌하고, 하나가 죽었을 때의 영향도 크다.

```mermaid
flowchart TB
  W[웹] --> G[공용 게이트웨이]
  M[모바일] --> G
  G --> O[주문 서비스]
  G --> P[상품 서비스]
```

BFF(Backend For Frontend)는 웹과 모바일처럼 클라이언트별로 게이트웨이를 나눈다. 모바일에는 가벼운 데이터를, PC에는 더 많은 데이터를 주도록 맞출 수 있고, 강의에서는 가장 많이 쓰이는 방식으로 소개한다.

```mermaid
flowchart TB
  W[웹] --> WG["웹용<br/>게이트웨이"]
  M[모바일] --> MG["모바일용<br/>게이트웨이"]
  WG --> O[주문 서비스]
  WG --> P[상품 서비스]
  MG --> O
  MG --> P
```

Hierarchical은 앞단의 Edge가 DDoS 방어 같은 보안을, 뒷단의 Internal이 상세 라우팅을 맡는다. 대규모 글로벌 서비스에 많이 쓰지만 그만큼 복잡하다.

```mermaid
flowchart TB
  W[웹] --> E["Edge<br/>보안"]
  M[모바일] --> E
  E --> I["Internal<br/>상세 라우팅"]
  I --> O[주문 서비스]
  I --> P[상품 서비스]
```

구현체는 팀 상황에 맞춘다. 코드로 만든다면 Spring Cloud Gateway 같은 선택지가 있고, Nginx나 Kong은 설정 파일로 관리하며, AWS API Gateway는 완전 관리형이지만 비용을 살펴야 한다.

### 게이트웨이에 넣지 않을 기능

강사는 게이트웨이를 요리사가 아닌 교통경찰에 비유한다. 업무 DB 조회나 트랜잭션 처리, "VIP면 할인" 같은 규칙은 게이트웨이에 넣지 않는다.
**게이트웨이에는 공통 관심사만 두고 비즈니스 로직은 각 서비스에 둔다.** 여러 응답을 합치는 일도 게이트웨이가 맡을 수 있지만 과하면 병목이 된다. 다만 어느 정도부터 과한지 정해진 기준은 강의에도 없었다.

게이트웨이가 죽으면 뒤의 모든 서비스가 마비되므로 이중화는 필수다. 네트워크를 한 번 더 거치는 만큼 로직도 가볍게 유지한다.
그런데 게이트웨이 자체가 멀쩡해도 뒤쪽 서비스를 기다리다 함께 멈추는 문제는 이중화로 풀리지 않는다.

## Circuit Breaker의 상태 전이

Circuit Breaker는 집의 전기 차단기처럼 동작한다. 호출 대상이 에러를 내거나 느려지면 회로를 끊고, 그 뒤의 호출은 기다리지 않고 바로 실패로 돌려준다. 이것을 빠른 실패(Fail Fast)라고 한다.

```mermaid
stateDiagram-v2
  [*] --> CLOSED
  CLOSED --> OPEN: 에러율 50% 이상
  OPEN --> HALF_OPEN: 1분 경과
  HALF_OPEN --> CLOSED: 테스트 호출 성공
  HALF_OPEN --> OPEN: 테스트 호출 실패
```

CLOSED가 전기가 통하는 정상 상태이고 OPEN이 차단 상태라, 처음 보면 이름이 반대로 느껴질 수 있다. OPEN에서 일정 시간이 지나면 HALF-OPEN으로 바뀌어 요청을 조금만 흘려보내 회복했는지 확인한다.

그림의 50%와 1분은 [Resilience4j](https://resilience4j.readme.io/docs/circuitbreaker)의 기본값과 같다. 하지만 나머지 기본값까지 그대로 쓰면 회로가 필요한 순간에 열리지 않을 수 있다.

### 호출량에 맞춘 Resilience4j 설정

Resilience4j는 기본 설정에서 최근 호출 100번으로 실패율을 계산하고, 100번이 쌓이기 전에는 판단하지 않는다. 추천 API가 초당 5번 불린다면 시작하고 20초 동안은 회로가 열릴 수 없고, 그 뒤에도 장애가 난 지 10초쯤 지나 실패가 50번 쌓여야 열린다.
느린 호출의 기준도 기본값이 60초라, 추천 API가 10초씩 걸려도 에러만 나지 않으면 정상으로 센다. 처음의 메인 페이지처럼 응답을 기다리다 멈추는 상황을 막으려면 호출량과 평소 응답 시간에 맞춰 값을 바꿔야 한다.

```yaml
resilience4j:
  circuitbreaker:
    instances:
      recommend:                        # 추천 API 전용 회로
        slidingWindowType: TIME_BASED
        slidingWindowSize: 10           # 최근 10초의 호출로 판단
        minimumNumberOfCalls: 20
        failureRateThreshold: 50
        slowCallDurationThreshold: 500ms
        slowCallRateThreshold: 50       # 절반이 500ms를 넘어도 연다
        waitDurationInOpenState: 10s
        permittedNumberOfCallsInHalfOpenState: 3
```

초당 5번이면 10초 동안 50번이 쌓이므로, 장애가 난 지 5초쯤이면 실패가 절반에 이르러 회로가 열린다. 500ms는 평소 응답의 99%가 200ms 안에 온다고 가정하고 여유를 둔 값이다. 평소 응답 시간을 먼저 재고 그보다 크게, 호출 타임아웃보다는 작게 잡는다. 느린 호출도 끝나야 집계되므로, 타임아웃이 없으면 응답을 기다리는 호출은 회로가 세지 못한다.

### 호출하는 쪽의 회로 배치

회로는 호출하는 쪽에 둔다. 이미 죽은 서비스에는 상태를 물어볼 수 없으니, 부르는 쪽이 판단해서 끊어야 한다.

```mermaid
flowchart LR
  U[클라이언트] --> G["게이트웨이<br/>1차 방어선"]
  G -->|회로| O["주문 서비스<br/>2차 방어선"]
  G -->|회로| R[추천 서비스]
  O -->|회로| P[결제 서비스]
```

게이트웨이가 1차 방어선이고, 다른 서비스를 부르는 서비스 내부의 회로가 2차 방어선이다. 게이트웨이의 회로는 주문 서비스가 결제 서비스를 부르는 구간까지 지켜 주지 못하므로 어느 한쪽만으로는 부족하다.

### 회로가 열렸을 때의 Fallback

회로가 열렸을 때 무엇을 보여 줄지도 정한다. 추천 API가 다운됐다면 미리 만들어 둔 인기 상품 목록을 보여 주거나 그 영역만 숨긴다. 완벽하지 않아도 동작은 하게 두는 방식이라 Graceful Degradation이라고 부른다.
이때 대신 실행하는 처리가 Fallback이다.

```java
@CircuitBreaker(name = "recommend", fallbackMethod = "popularProducts")
public List<Product> recommend(long userId) {
    return recommendClient.fetch(userId);
}

// 원래 메서드의 파라미터에 예외 하나를 더한 형태여야 한다
private List<Product> popularProducts(long userId, Exception e) {
    return popularProductCache.get();
}
```

Resilience4j에서는 [회로가 닫혀 있어도](https://resilience4j.readme.io/docs/getting-started-3) 호출이 실패하면 Fallback이 실행될 수 있으니, 회로가 열렸을 때만 실행된다고 가정하지 않는다.

## 장애를 키우는 재시도와 타임아웃 설정

회로와 재시도, 타임아웃을 함께 쓸 때 서로 맞추지 않으면 역효과가 난다.

### 계층별 재시도와 Retry Storm

계층마다 재시도를 걸면 요청이 곱으로 늘어난다. 게이트웨이와 서비스가 각각 3번씩 시도하게 해 두면 사용자가 버튼을 한 번 눌러도 장애 난 서버에는 요청이 9번 간다. 이를 Retry Storm이라고 하며, 재시도는 한 계층에서만 한다.
Resilience4j에서 둘을 함께 쓰면 기본 순서상 재시도가 회로를 바깥에서 감싼다. 재시도 한 번 한 번이 회로에 호출로 기록되고, 회로가 열려 거절된 호출까지 다시 시도할 수 있다. 그래서 회로가 열렸을 때 나는 `CallNotPermittedException`은 재시도 대상에서 뺀다.

### 안쪽부터 더하는 타임아웃 계산

타임아웃은 안쪽을 더 짧게 둔다. 게이트웨이가 1초, 안쪽 서비스가 5초라면 게이트웨이는 1초 만에 포기하지만 서비스는 받을 사람이 없는 일을 계속한다. 이런 요청이 쌓이면 DB 커넥션과 스레드가 고갈된다.
안쪽에 재시도가 있으면 그 시간까지 더해야 한다. 주문 서비스가 재고 서비스를 타임아웃 1초로 최대 2번, 0.2초 간격으로 부르고 자기 일에 0.3초를 쓴다면 최악의 경우는 이렇다.

```text
1초 × 2번 + 0.2초 + 0.3초 = 2.5초
```

그러면 게이트웨이의 타임아웃은 2.5초보다 길어야 하고, 3초쯤이 맞는다. 사용자를 3초나 기다리게 할 수 없다면 게이트웨이 값만 줄이지 말고 안쪽의 타임아웃이나 재시도 횟수를 함께 줄인다.
결제처럼 상태를 바꾸는 호출은 [멱등 키](/sa-distributed-styles/) 없이 재시도하지 않는다. 타임아웃이 났어도 이미 처리됐을 수 있기 때문이다.

### 회로의 범위와 적용 대상

회로는 의존성마다 나눈다. 모든 API가 회로 하나를 함께 쓰면 이메일 서버 하나가 죽었을 때 상관없는 메인 페이지까지 차단된다. **장애를 가두려고 넣은 회로도 범위를 잘못 잡으면 장애를 퍼뜨린다.**

회로가 어울리지 않는 곳도 있다. [Azure 문서](https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker)는 인메모리 자료구조 같은 로컬 자원에 쓰면 오버헤드만 늘고, 비즈니스 로직의 예외 처리를 대신하는 용도로도 맞지 않는다고 설명한다.

## 마무리

메인 페이지를 살리려면 추천 API를 고치는 것보다 먼저 그 응답을 기다리지 않게 해야 한다. 게이트웨이에서 추천 호출만 따로 끊고 인기 상품 목록을 대신 내주면, 추천이 죽어도 나머지 화면은 뜬다.

보호 장치는 넣는 것보다 맞추는 일이 더 까다롭다. 게이트웨이를 운영하고 있다면 이 세 가지를 확인해 볼 만하다.

- 재시도를 몇 개의 계층에서 하고 있는가?
- 안쪽 타임아웃이 바깥쪽보다 짧은가?
- 회로 하나가 열렸을 때 상관없는 기능까지 막히지 않는가?

---

# Reference

- [Resilience4j: CircuitBreaker](https://resilience4j.readme.io/docs/circuitbreaker)
- [Resilience4j: Getting Started (Spring Boot)](https://resilience4j.readme.io/docs/getting-started-3)
- [Resilience4j: Retry](https://resilience4j.readme.io/docs/retry)
- [Azure Architecture Center: Circuit Breaker pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/circuit-breaker)
- [OWASP: Microservices Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Microservices_Security_Cheat_Sheet.html)
