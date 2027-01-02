---
title: "[SW Architecture] 헥사고날 아키텍처"
date: 2027-01-01 21:17:07 +0900
categories: [sa-pattern, study]
tags: [software-architecture, hexagonal-architecture, ports-and-adapters, dip]
excerpt: "업무 로직을 기술에서 떼어 놓는 구조와, 그 경계를 유지할 만한 시스템의 조건"
summary:
  - "헥사고날 아키텍처는 업무 로직을 안쪽에, 기술을 바깥쪽에 두고 코드 의존이 안쪽만 향하게 한다."
  - "포트는 바깥과 나누는 대화의 규약이고, 어댑터는 바깥 기술을 그 규약에 맞추는 구현이다."
  - "변경의 영향을 격리하는 대신 객체 변환과 인터페이스가 늘어난다."
  - "카카오뱅크와 카카오페이의 결과를 비교하면 경계를 유지할 가치가 있는 조건이 드러난다."
header:
  teaser: /assets/images/posts/software-architecture/course-thumbnail.png
---

## 같은 구조를 키운 팀과 걷어낸 팀

카카오뱅크의 메시지 허브는 헥사고날 아키텍처를 도입해 재사용과 확장이 쉬워졌다고 했다. 반면 카카오페이의 홈 서버는 도입했던 헥사고날을 걷어냈고, 코드가 8,000줄 이상 줄었다.

같은 패턴인데 한쪽에서는 이점이 되고 다른 쪽에서는 비용이 됐다. 어느 팀이 더 잘 구현했는지로만 설명하기는 어렵다.

이 패턴을 쓰면 필드가 거의 같은 주문 클래스가 세 개씩 생기기도 한다. 그 번거로움이 어떤 시스템에서는 규칙을 지켜 주고, 어떤 시스템에서는 고칠 곳만 늘린다.

## 업무 규칙과 기술이 섞인 코드

주문을 처리하는 메서드 하나를 보자.

```java
public void placeOrder(OrderRequest req) {
    if (req.totalAmount() < 10_000)                            // 업무 규칙
        throw new IllegalArgumentException("최소 주문 금액 미달");
    OrderEntity saved = orderRepo.save(OrderEntity.from(req)); // JPA
    paymentClient.post().uri("/pay").bodyValue(req)            // HTTP
        .retrieve().toBodilessEntity().block();
    kafka.send("order-placed", saved.getId().toString());      // Kafka
}
```

최소 주문 금액은 회사가 정한 규칙이라 저장을 JPA로 하든 SQL로 하든 달라지지 않는다. 그런데 이 규칙 하나를 테스트하려면 Spring과 DB를 띄우거나 JPA, 결제 클라이언트, Kafka를 모두 Mock으로 만들어야 한다.
결제사를 바꿀 때도 주문 규칙이 있는 코드를 고치게 된다. 새벽 배치나 다른 서비스의 메시지로 주문이 들어온다면 같은 규칙을 또 구현할 수도 있다.

[계층형](/sa-monolithic-styles/)으로 나누면 해결될 것 같지만, 이 패턴을 만든 앨리스터 코번은 2005년 글에서 사람들이 계층 사이의 선을 진지하게 지키지 않아 업무 로직이 샌다고 짚었다. 할인 계산이 컨트롤러에 있거나 재고 조건이 SQL의 WHERE 절에 들어가 있는 경우다.
그래서 웹, 배치, 테스트 중 어디서 부르든 똑같이 동작하고, 실제 DB 없이도 업무 로직만 따로 테스트할 수 있는 구조를 만들려고 했다.

## 포트와 어댑터의 구조

위아래로 쌓는 대신 안과 밖을 나눈다. 안쪽에는 업무 로직을, 바깥쪽에는 웹과 DB 같은 기술을 둔다. 육각형은 여러 포트를 둘레에 그리려고 고른 모양이고 여섯 면에 의미는 없다. 정식 이름도 Ports and Adapters다.

포트는 애플리케이션이 바깥과 나누는 목적 있는 대화다. "주문을 저장한다", "결제를 요청한다"처럼 무엇을 위한 연결인지가 분명하다. 어댑터는 바깥 기술을 이 규약에 맞춰 주는 구현이라, USB 규격만 맞으면 마우스든 외장 디스크든 꽂을 수 있는 것처럼 한 포트에 여러 개를 끼울 수 있다.
행위마다 인터페이스를 하나씩 만들라는 이야기는 아니다. 코번은 실제로 포트를 2~4개 정도 두는 경우가 많다고 했다.

### Driving과 Driven의 구분

```mermaid
flowchart LR
  W[웹 컨트롤러] --> S
  K1[Kafka 리스너] --> S
  T[테스트 코드] --> S
  subgraph IN["안쪽: 업무 로직"]
    S[PlaceOrderService] --> P["OrderRepository<br/>포트"]
  end
  P ~~~ J[JPA 어댑터]
  P ~~~ M[메모리 어댑터]
  J -.->|구현| P
  M -.->|구현| P
```

애플리케이션을 부르는 왼쪽을 Driving, 애플리케이션이 부르는 오른쪽을 Driven이라고 한다. 기술 이름이 아니라 누가 먼저 말을 거는지로 나누기 때문에 Kafka는 양쪽에 다 나올 수 있다. 메시지를 받아 업무 로직을 부르는 리스너는 Driving이고, 이벤트를 내보내는 어댑터는 Driven이다.

**실행 흐름은 왼쪽에서 들어와 오른쪽으로 나가지만, 코드 의존은 양쪽 모두 안쪽을 향한다.** 오른쪽은 두 방향이 반대라서 의존을 뒤집는 장치가 필요하다.

### 포트 인터페이스를 이용한 의존성 역전

저장 포트를 업무 로직 쪽에 두고 바깥의 어댑터가 구현하게 한다.

```java
// 안쪽: 업무 로직이 정한 포트
public interface OrderRepository {
    void save(Order order);
}

public class PlaceOrderService {
    private final OrderRepository repo;   // 포트만 안다

    public PlaceOrderService(OrderRepository repo) { this.repo = repo; }

    public void place(Order order) {
        order.validate();                 // 주문 규칙
        repo.save(order);
    }
}

// 바깥: 기술별 어댑터가 포트를 구현
public class JpaOrderAdapter implements OrderRepository {
    public void save(Order order) { /* JPA로 저장 */ }
}
```

업무 로직은 JPA를 모르고, JPA 어댑터가 업무 로직의 포트를 안다.
이 방향을 빌드 구조로 강제하기도 한다. 우아한형제들 기술블로그의 사례(2023년 7월)는 안과 밖을 패키지가 아니라 모듈로 나눴다. 의존성을 선언하지 않은 모듈의 코드는 가져다 쓸 수 없으므로 업무 로직이 바깥 기술을 참조할 길이 막힌다.

### 메모리 어댑터를 이용한 규칙 테스트

업무 로직이 포트만 알기 때문에, 테스트할 때는 주문을 리스트에 담아 두는 메모리 어댑터를 끼운다.

```java
class MemoryOrderRepository implements OrderRepository {
    final List<Order> saved = new ArrayList<>();
    public void save(Order order) { saved.add(order); }
}

@Test
void 최소_주문_금액에_못_미치면_저장하지_않는다() {
    var repo = new MemoryOrderRepository();
    var service = new PlaceOrderService(repo);

    assertThrows(IllegalArgumentException.class, () -> service.place(new Order(9_000)));
    assertTrue(repo.saved.isEmpty());
}
```

처음의 `placeOrder()`에서는 DB와 결제 클라이언트, Kafka를 준비해야 했던 규칙을 객체 두 개로 검증한다.
다만 이 테스트는 JPA 매핑이나 SQL이 맞는지는 알려 주지 않는다. 어댑터는 실제 DB를 붙인 테스트로 따로 확인해야 한다.

## 경계를 유지하는 비용

안과 밖을 오갈 때마다 객체를 변환해야 한다. 같은 주문이 `OrderRequest`, `Order`, `OrderEntity` 세 클래스로 나뉘고, 필드 하나를 추가하면 세 곳을 함께 고친다. 포트마다 인터페이스가 늘고, 새로 합류한 개발자는 이 구조부터 이해해야 한다.

기술을 바꾸는 비용이 사라지지도 않는다. 결제사를 바꾸면 어댑터는 여전히 다시 만들어야 한다. **헥사고날은 변경 비용을 없애지 않고 변경의 영향이 업무 로직까지 번지지 않게 격리한다.**
그러니 격리해서 지킬 업무 로직이 얼마나 있는지가 이 비용의 값어치를 정한다.

### 카카오뱅크와 카카오페이의 차이

| 구분 | 카카오뱅크 메시지 허브 (2023) | 카카오페이 홈 서버 (2025) |
| --- | --- | --- |
| 역할 | 고객 알림을 여러 채널로 발송 | 여러 서비스의 정보를 모아 홈 화면을 구성 |
| 안쪽의 업무 로직 | 4개 서비스가 공유할 코어 로직이 있었다 | 모아서 보여 주는 일이 중심이라 고유한 로직이 뚜렷하지 않았다 |
| 바깥의 연동 | DB, 메시지 큐, 발송 시스템 등 | 연동 서버 23개, 나가는 포트 40개 이상 (2023년 개편 기준) |
| 결과 | 코어와 어댑터를 서비스별로 조합해 재사용 | 구조 비용이 계속 늘어 걷어냄 |

카카오페이 홈 서버는 연동 인터페이스가 이미 외부 변경을 막고 있어서 헥사고날이 주려던 이점과 겹쳤다. HTTP API 컴포넌트 하나만 돌고 있어 코어를 떼어 놓아도 재사용할 곳이 없었다.
반면 카카오뱅크에는 여러 서비스가 함께 쓸 코어가 있었다.

## 헥사고날의 도입 조건

카카오페이 팀은 도입하고 걷어낸 경험에서 세 조건을 정리했다. 도메인 모델을 확실하게 정의할 수 있고, 외부 의존성이 많지 않고, 코어 모듈을 사용하는 모듈이 2개 이상인 서비스다. 한 팀의 기준이지만 앞의 표와 겹쳐 보면 왜 이런 조건이 나왔는지 이해된다.

강의에서도 주문, 정산, 대출 심사처럼 업무 규칙이 복잡하고 오래 유지되거나, 같은 로직을 웹과 배치와 메시지에서 함께 쓸 때 검토해 보라고 한다.
CRUD 위주라 규칙이 단순하거나, 외부 데이터를 모아서 보여 주기만 하거나, 수명이 짧은 시스템이라면 잘 짠 계층형으로도 충분할 수 있다.

## 마무리

두 팀의 결과를 가른 건 경계 안쪽에 지키고 재사용할 로직이 있었는지였다. 세 벌의 주문 클래스는 규칙이 복잡하고 여러 입구에서 쓰일 때 제값을 하고, 데이터를 모아 보여 주기만 하는 곳에서는 유지할 비용으로 남는다.

도입을 고민한다면 구조를 그리기 전에 핵심 업무 로직이 지금 무엇에 의존하는지부터 찾아본다. 규칙 하나를 테스트하려고 DB와 메시지 브로커까지 띄우고 있다면 경계를 세울 이유가 있다. 반대로 안쪽에 넣을 규칙이 잘 떠오르지 않는다면 아직 필요하지 않은 구조일 수 있다.

---

# Reference

- [카카오뱅크 기술블로그: 유일한 멀티모듈 헥사고날 아키텍처 : 메시지 허브 적용기](https://tech.kakaobank.com/posts/2311-hexagonal-architecture-in-messaging-hub/)
- [카카오페이 기술 블로그: Hexagonal Architecture, 진짜 하실 건가요?](https://tech.kakaopay.com/post/home-hexagonal-architecture/)
- [우아한형제들 기술블로그: Spring Boot Kotlin Multi Module로 구성해보는 헥사고날 아키텍처](https://techblog.woowahan.com/12720/)
- [Alistair Cockburn: Hexagonal Architecture](https://alistair.cockburn.us/hexagonal-architecture)
