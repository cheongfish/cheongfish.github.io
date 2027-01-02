---
title: "[SW Architecture] Strangler Fig"
date: 2027-01-01 21:16:07 +0900
categories: [sa-pattern, study]
tags: [software-architecture, strangler-fig, legacy, anti-corruption-layer, migration]
excerpt: "레거시를 멈추지 않고 기능을 하나씩 옮기는 방법과, 옮기는 동안 드는 비용"
summary:
  - "Strangler Fig는 레거시의 기능을 하나씩 새 시스템으로 옮기고 마지막에 레거시를 걷어내는 패턴이다."
  - "앞단의 요청, 시스템 사이의 흐름, 코드 안쪽 가운데 가로챌 수 있는 경계를 찾아 책임을 옮긴다."
  - "전환하는 동안만 쓰는 퍼사드, 번역 계층, 동기화 코드도 일정과 비용에 넣는다."
  - "레거시 규모가 작거나 책임을 나눠 보낼 지점이 없으면 맞지 않는다."
header:
  teaser: /assets/images/posts/software-architecture/course-thumbnail.png
---

## 미들웨어를 바꾼 뒤 상품이 빠진 리포트

레거시 연동 미들웨어를 새 시스템으로 교체했더니 업무 리포트에서 상품이 빠졌다. 강의에서 소개한 사례인데, 원인은 새로 만든 기능 안에 있지 않았다.

전체를 한 번에 바꾸는 부담을 피하려고 조금씩 옮겨도 이런 일이 생긴다. 어디까지 옮겨졌는지가 요청이 지나가는 길만 봐서는 드러나지 않기 때문이다.

옮기는 중간에는 더 애매한 순간도 온다. 주문은 새 시스템이 맡는데 재고는 아직 레거시에 있다면, 새 코드가 레거시의 `'01'` 같은 고객 구분 코드를 그대로 다뤄야 할까. 새로 만든 시스템이 속으로는 레거시를 닮아 갈 수 있다.

## 빅뱅 전환의 어려움과 점진적 전환

전체를 새로 만들어 한 번에 바꾸는 방식을 빅뱅 전환이라고 한다. 몇 년이 걸리는데 현업은 그동안 새 기능을 기다려 주지 않고, 오래된 시스템일수록 실제로 어떻게 동작하는지 정리하기도 어렵다.
"현행 기능을 모두 그대로 옮기자"는 목표가 이 방식을 부르기도 한다. 마틴 파울러의 지적처럼 기존 기능 중에는 다시 만들 필요가 없는 것도 많으니, 전환은 옮길 기능을 고르는 일부터 시작한다.

Strangler Fig는 기능을 하나씩 새 시스템으로 옮기고, 옮기지 않은 기능은 레거시가 계속 맡는다. 레거시의 범위가 점점 줄다가 마지막에 걷어낸다.
이름은 숙주 나무를 지지대 삼아 자라다가 결국 그 자리를 대신하는 교살무화과에서 왔다. 파울러가 이미 현장에서 쓰이던 방식에 이름을 붙여 2004년 Strangler Application이라는 제목으로 소개했고, 2019년에 지금의 이름으로 바꿨다.

파울러도 이 방식이 전환을 쉽게 만들지는 않는다고 말한다. 투자와 효과를 조금씩 나눌 뿐이고, 그 덕분에 실패의 영향을 옮긴 조각 하나로 줄이기 쉽고 먼저 옮긴 기능부터 효과를 본다.

### 먼저 옮길 기능의 선택

첫 조각은 경계가 분명하고, 잘못돼도 영향이 작으면서, 옮긴 효과가 현업에 보이는 기능이 좋다. 쇼핑몰이라면 데이터를 바꾸지 않는 상품 조회가 주문보다 먼저다.
주문은 재고, 회원 등급, 정산까지 얽혀 있어서 먼저 옮기면 레거시를 부르는 코드부터 잔뜩 만들게 된다. 반대로 아무도 쓰지 않는 기능은 옮기기 쉬워도 얻을 것이 없으니, 옮기지 말고 버릴 후보로 둔다.

## 흐름을 가로채는 위치와 결과 검증

**레거시의 기존 흐름에서 경계(seam)를 찾아 흐름을 가로채고, 책임을 조금씩 새 시스템으로 옮긴다.** 요청이 한 입구로 들어오는지, 시스템끼리 데이터를 주고받는지, 바꿀 대상이 코드 안쪽에 있는지에 따라 가로챌 위치가 달라진다.

### 앞단의 퍼사드

가장 많이 쓰는 방법은 프록시나 [API Gateway](/sa-api-gateway-circuit-breaker/)를 앞단에 두는 것이다.

```mermaid
flowchart LR
  U[클라이언트] --> F[퍼사드]
  F -->|옮긴 기능| N[새 시스템]
  F -->|남은 기능| L[레거시]
```

퍼사드가 기능마다 어디로 보낼지 정하므로 호출하는 쪽은 기능이 옮겨져도 바꿀 것이 없다. Nginx로 만든다면 상품 조회의 10%만 새 시스템으로 보내는 설정은 이렇다.

```nginx
# 같은 사용자는 항상 같은 쪽으로 간다
split_clients "$cookie_uid" $product_backend {
    10%     new_system;
    *       legacy;
}

server {
    listen 80;
    location /products/ { proxy_pass http://$product_backend; }
    location /          { proxy_pass http://legacy; }
}
```

문제가 생기면 `10%` 줄을 지워 모두 레거시로 되돌리고, 괜찮으면 비율을 올린다. 다만 이렇게 쉽게 되돌리는 건 조회라서 가능하다.
주문처럼 데이터를 쓰는 기능은 새 시스템이 받은 주문이 레거시에도 있어야 되돌릴 수 있다. 그래서 되돌아갈 길을 남기려면 새 시스템에서 레거시로 거꾸로 맞추는 동기화까지 준비하고, 언제 그 길을 닫을지도 정한다.

모든 요청이 지나가는 만큼 퍼사드 자체도 살펴야 한다. 이중화하지 않으면 단일 장애 지점이 되고, 용량이 모자라면 병목이 된다.

### 메시지 큐와 DB 변경

배치나 연계처럼 시스템끼리 주고받는 흐름은 메시지 큐에서 가로챌 수 있다. 레거시가 주문 이벤트를 큐에 발행한다면 새 시스템도 같은 이벤트를 받아, 처음에는 관찰만 하다가 기능의 책임을 넘겨받는다.

큐도 앞단도 없다면 DB에서 가로챈다. 주문 테이블이 바뀔 때 트리거가 변경 내역을 아웃박스 테이블에 적고, 동기화 프로세스가 이를 읽어 새 시스템에 반영한다. 요즘은 트리거 대신 CDC를 쓰는 경우도 많다.
다만 [Patterns of Legacy Displacement](https://martinfowler.com/articles/patterns-legacy-displacement/event-interception.html)는 변경이 레거시 DB까지 도달했다면 가로채기에는 이미 늦었다고 볼 수도 있다고 적는다. 앞에서 가로챌 곳을 먼저 찾아보는 편이 낫다.

### 코드 안쪽의 Branch by Abstraction

바꿀 대상이 애플리케이션 안의 모듈이면 그 앞에 추상화 계층을 둔다. 주문 서비스가 레거시 결제 모듈을 직접 부르고 있었다면 `PaymentGateway`라는 추상화를 거치게 하고, 그 뒤의 구현을 새 결제 모듈로 조금씩 바꾼다. 주문 서비스는 어느 쪽이 처리하는지 알 필요가 없다.

### 새 구현과 레거시의 결과 비교

추상화 계층이 있으면 바꾸기 전에 새 구현이 맞는지도 확인할 수 있다. 결과는 레거시 것을 돌려주면서 새 구현도 함께 불러 둘을 비교한다. 상품 가격 계산을 옮기는 경우라면 이런 모양이다.

```java
public Price priceOf(long productId) {
    Price expected = legacy.priceOf(productId);
    try {
        Price actual = renewed.priceOf(productId);
        if (!expected.equals(actual)) mismatchLog.record(productId, expected, actual);
    } catch (Exception e) {
        mismatchLog.recordError(productId, e);   // 새 구현이 실패해도 사용자는 모른다
    }
    return expected;
}
```

GitHub도 권한 검사 코드를 새로 쓸 때 [이 방식](https://github.blog/engineering/infrastructure/scientist/)으로 두 코드의 차이를 모아, 차이가 없어질 때까지 고쳤다.
단, 결제처럼 부작용이 있는 코드에 쓰면 결제가 두 번 나간다. GitHub도 읽기 작업에만 쓴다고 밝혔다. 위 코드는 새 구현을 기다리는 만큼 응답도 늦어지므로 일부 요청에만 켠다.

## 과도기 아키텍처와 Anti-Corruption Layer

두 시스템이 함께 돌아가는 동안에는 전환이 끝나면 대부분 버릴 구조가 필요하다. 요청을 나누는 퍼사드, 모델을 번역하는 계층, 데이터를 맞추는 동기화 코드가 여기에 든다.
버릴 코드를 왜 만드느냐는 반론이 나오기 쉽지만, **과도기 아키텍처는 전환의 위험을 줄이는 데 쓰는 비용이다.** 처음부터 일정과 비용에 넣지 않으면 나중에 숨은 비용으로 나타난다.

앞에서 본 `'01'` 코드가 번역 계층이 필요한 경우다. Anti-Corruption Layer(부패 방지 계층)를 두면 레거시의 `'01'`을 새 시스템의 `INDIVIDUAL`로 바꿔 주므로, 레거시의 사정은 그 안에 갇히고 새 시스템은 자기 모델로만 말한다.
[DDD 글](/sa-ddd-strategic-design/)의 컨텍스트 맵에서 본 ACL과 같은 패턴이다. 호출이 한 단계 늘고 관리할 대상도 생기므로, 두 모델이 크게 다르지 않으면 두지 않는 편이 나을 수 있다.

### 리포트로 이어지던 숨은 데이터 흐름

처음의 리포트에서 상품이 빠진 이유도 이 과도기에 있었다. 기존 미들웨어의 DB가 배치와 저장 프로시저로 데이터 웨어하우스에 복제되고 있었는데 아무도 이 연결을 의식하지 못했다.

```mermaid
flowchart LR
  L[레거시 미들웨어] --> LD[(미들웨어 DB)]
  LD -.->|놓친 복제| W[(데이터 웨어하우스)]
  W --> R[업무 리포트]
  N[새 시스템] -->|나중에 추가한 연결| W
```

새 시스템의 데이터를 웨어하우스에 넣는 연결을 추가해서 해결했고, 이 연결도 과도기 아키텍처의 일부가 됐다. 기능을 옮길 때는 요청을 보내는 쪽뿐 아니라 그 기능의 데이터를 뒤에서 읽어 가던 곳까지 찾아야 한다.

## 점진적 전환의 적용 기준

레거시를 바꾸기로 이미 정했다면, 빅뱅과 점진적 전환 중 하나를 고르는 일이 남는다.
10년 넘게 고쳐 와 동작을 다 파악하기 어렵거나, 24시간 서비스라 멈출 수 없거나, 현업 요구가 계속 들어와 일부 기능부터 효과를 내야 한다면 점진적 전환을 검토할 만하다. 요구사항에서는 "무중단 전환", "단계별 오픈", "병행 운영" 같은 표현으로 드러난다.

반대로 규모가 작고 업무가 단순하면 빅뱅 전환이 더 간단하다. 책임을 나눠 보낼 지점을 만들기 어렵거나, 레거시 소스를 고칠 수 없어 내부 기능을 끄지 못하거나, 레거시를 빨리 걷어내야 할 때도 맞지 않는다.

기술만 바꿔서는 끝까지 가기 어렵다. 파울러는 레거시를 그것을 만든 조직 절차와 설계 사고의 결과물로 본다. 작게 자주 배포할 수 있는지, 변경 승인 절차가 전환 속도를 막지 않는지도 함께 살핀다.

## 마무리

리포트에서 상품이 빠진 사례를 보면 기능을 옮기는 일과 레거시를 대신하는 일은 범위가 다르다. 화면과 API가 새 시스템으로 넘어왔어도 누군가 레거시의 데이터를 읽고 있다면 아직 옮길 것이 남아 있다.

두 시스템을 함께 운영하는 기간이 길어질수록 과도기 코드도 오래 남는다. **전환은 레거시가 사라져야 끝난다.** 그래서 계획을 세울 때도 새 시스템을 여는 날까지가 아니라 레거시를 걷어내는 날까지의 비용을 넣는다.

---

# Reference

- [Martin Fowler: Strangler Fig](https://martinfowler.com/bliki/StranglerFigApplication.html)
- [Patterns of Legacy Displacement](https://martinfowler.com/articles/patterns-legacy-displacement/)
- [Patterns of Legacy Displacement: Event Interception](https://martinfowler.com/articles/patterns-legacy-displacement/event-interception.html)
- [Azure Architecture Center: Strangler Fig pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/strangler-fig)
- [GitHub Blog: Scientist: Measure Twice, Cut Over Once](https://github.blog/engineering/infrastructure/scientist/)
