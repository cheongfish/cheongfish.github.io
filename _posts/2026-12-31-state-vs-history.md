---
title: "[Data] 배송지 변경 문의로 알아보는 현재 상태와 변경 이력의 저장"
date: 2026-12-31 20:00:00 +0900
categories: [data-pipeline, concept]
tags: [data-engineering, change-data-capture, event-log, event-sourcing, snapshot]
excerpt: "주문의 현재 상태만 남길 때와 변경 과정까지 남길 때 답할 수 있는 질문과 떠안는 비용을 비교한 글"
summary:
  - "현재 상태만 저장하면 단순하지만, 덮어쓴 값과 바뀐 시점은 남지 않는다."
  - "변경 이력은 애플리케이션, 데이터베이스 로그, 테이블 스냅샷에서 얻을 수 있고 위치마다 남는 정보가 다르다."
  - "이력으로 다시 계산할 수 있는 범위는 이력을 얼마나 오래 보관하는지에 달려 있다."
  - "이력을 남기면 옛 구조를 읽는 일, 재처리, 개인정보 삭제까지 함께 설계해야 한다."
---

## 배송지 문의에 답하지 못하는 주문 테이블

"출고 전에 배송지를 바꿨는데 왜 예전 주소로 왔나요?"
고객 문의를 받고 주문 1024번을 조회하면 `orders` 테이블에는 새 주소 하나만 나온다.
고객이 주소를 바꾼 것은 알겠는데, 출고 전에 바꿨는지는 이 행만 봐서는 알 수 없다.

주문 데이터는 서비스 DB에 저장된 뒤에도 여러 곳을 거쳐 간다.

```mermaid
flowchart TB
    A["주문 서비스 DB"] --> B["수집"]
    B --> C["이벤트 로그"]
    C --> D["분석 테이블"]
    D --> E["매출 화면, 리포트"]
```

이 흐름의 뒤쪽 어딘가에는 옛 주소가 남아 있을지도 모른다.
하지만 하루에 한 번 `orders`를 통째로 복사해 왔다면 뒤에도 새 주소만 있을 수 있고, 변경 기록을 모두 받아 왔는데도 주소가 바뀐 이유는 끝내 모를 수 있다.

## 현재 상태와 변경 이력의 차이

배송지를 바꾸는 가장 단순한 방법은 행을 덮어쓰는 것이다.

```sql
UPDATE orders
SET address_id = 72
WHERE order_id = 1024;
```

이 방식은 주문 하나에 행 하나만 두므로 조회가 쉽고 저장 공간도 적게 든다.
대신 전에 있던 `address_id`가 무엇이었는지, 언제 바뀌었는지는 덮어쓰는 순간 사라진다.

과정까지 남기려면 바뀐 사실을 새 행으로 추가한다.

```sql
INSERT INTO order_events
  (order_id, version, event_type, address_id, reason, occurred_at)
VALUES
  (1024, 2, 'ADDRESS_CHANGED', 72, 'CUSTOMER_REQUEST', '2026-12-30 14:05');
```

`SHIPPED` 이벤트도 같은 테이블에 쌓여 있다면, 두 이벤트의 시각을 비교해서 고객 문의에 답할 수 있다.

```sql
SELECT version, event_type, address_id, occurred_at
FROM order_events
WHERE order_id = 1024
ORDER BY version;
```

```
 version |   event_type    | address_id |     occurred_at
---------+-----------------+------------+---------------------
       1 | ORDERED         |         15 | 2026-12-30 09:10:00
       2 | ADDRESS_CHANGED |         72 | 2026-12-30 14:05:00
       3 | SHIPPED         |         15 | 2026-12-30 16:30:00
```

고객 말대로 주소는 출고 두 시간 반쯤 전에 바뀌었는데, 출고는 예전 주소인 15번으로 나갔다.
이제 바뀐 주소가 출고 작업에 왜 전달되지 않았는지를 찾으면 된다.

주문의 이벤트를 처음부터 순서대로 적용하면 현재 상태가 나오고, 중간에 멈추면 그 시점의 상태가 나온다.
환불액 계산에 버그가 있었다면 코드를 고친 뒤 같은 이벤트로 다시 계산할 수도 있다.

다만 이벤트를 남긴다고 모두 이벤트 소싱(Event Sourcing)은 아니다.
[Martin Fowler](https://martinfowler.com/eaaDev/EventSourcing.html)는 객체에 이력을 따로 두거나 로그 파일에 적는 것만으로도 충분한 기록은 얻을 수 있다고 하면서, 이벤트 소싱의 핵심은 모든 변경이 이벤트에서 시작되도록 보장하는 데 있다고 설명한다.
`orders`를 직접 고치고 `order_events`에도 한 줄 적는 구조라면, 누군가 이벤트 없이 `orders`만 고쳤을 때 둘이 어긋난다.
**이력이 참고 기록인지, 현재 상태를 만들어 내는 원본인지에 따라 지켜야 할 규칙이 달라진다.**

## 변경 이력을 얻는 위치와 남는 정보

이미 `UPDATE`로 덮어쓰는 서비스라도 이력을 얻을 방법은 있다.
다만 어디에서 얻느냐에 따라 중간 변경이 빠지기도 하고 이유가 빠지기도 한다.

### 변경 데이터 캡처와 사라지는 변경 이유

하루에 한 번 `orders`를 복사하면 복사한 시점의 상태만 남는다.
배송지를 오전에 두 번 바꿨다면 첫 번째 변경은 어느 사본에도 없다.

변경 데이터 캡처(Change Data Capture, CDC)는 이 빈틈을 메운다.
로그 기반 CDC는 DB가 변경을 적어 두는 트랜잭션 로그를 읽어서 추가, 수정, 삭제를 한 건씩 이벤트로 내보낸다.
처음 연결할 때 현재 상태를 한 번 통째로 읽고, 그 뒤로는 바뀐 내용만 따라간다.
[Debezium 문서](https://debezium.io/documentation/reference/stable/connectors/postgresql.html)가 설명하듯 PostgreSQL은 오래된 로그를 정리하기 때문에, CDC를 켜기 전에 일어난 변경까지 되살려 주지는 못한다.

이전 값이 항상 따라오는 것도 아니다.
PostgreSQL은 테이블의 `REPLICA IDENTITY` 설정에 따라 로그에 남기는 이전 값이 달라진다.
PostgreSQL 17에서 배송지를 바꾸고 변경 로그를 `test_decoding` 플러그인으로 읽으면 차이가 바로 보인다.

```
-- 기본값(DEFAULT): 15 → 72로 변경
table public.orders: UPDATE: order_id[integer]:1024 address_id[integer]:72 status[text]:'PAID'

-- FULL: 72 → 73으로 변경
table public.orders: UPDATE: old-key: order_id[integer]:1024 address_id[integer]:72 status[text]:'PAID'
                             new-tuple: order_id[integer]:1024 address_id[integer]:73 status[text]:'PAID'
```

기본값에서는 기본 키의 이전 값만, 그것도 키가 바뀐 수정에만 남는다. 그래서 첫 번째 변경에는 옛 주소 15가 없다.
옛 `address_id`까지 받으려면 `ALTER TABLE orders REPLICA IDENTITY FULL`로 바꿔야 하는데, 고칠 때마다 이전 행 전체를 로그에 쓰게 되므로 수정이 잦은 테이블이라면 로그가 얼마나 늘어나는지 먼저 재 본다.

그리고 CDC는 `address_id`가 바뀌었다는 사실만 안다.
고객이 요청했는지, 상담원이 오타를 고쳤는지는 서비스가 데이터로 남기지 않았다면 로그에도 없다.

CDC를 켜면 원본 DB도 함께 살펴야 한다.
PostgreSQL은 CDC가 아직 읽지 않은 로그를 지우지 않고 남겨 두기 때문에, 커넥터가 멈추면 원본 DB의 디스크가 차오른다.
읽는 쪽이 없는 상태로 200바이트짜리 문자열이 든 행을 200만 건 넣으면 로그 505MB가 그대로 남는다.
`max_slot_wal_keep_size`로 상한을 둘 수 있지만 [기본값은 무제한](https://www.postgresql.org/docs/17/runtime-config-replication.html)이다.
상한을 넘기면 아직 읽지 않은 로그가 지워져서, 현재 상태를 다시 통째로 읽더라도 그 사이의 변경은 이력에서 빠진다.
그래서 상한은 커넥터가 멈춰도 버텨야 하는 시간에 시간당 로그 발생량을 곱해서 잡고, 밀린 로그의 크기에 알림을 걸어 둔다.

### 큐와 로그의 보관 방식

변경 이벤트를 전달하는 통로도 이력이 남는지를 좌우한다.
메시지 큐는 할 일을 넘기는 데 맞춰져 있어서, 처리가 끝난 메시지는 보통 큐에서 사라진다.
반면 이벤트 로그는 읽은 뒤에도 기록을 남겨 두고, 소비자마다 자기가 읽은 위치를 따로 관리한다.
배송 알림을 한 번 보내는 일이라면 큐로 충분하지만, 나중에 생긴 분석 작업이 지난 주문까지 읽어야 한다면 로그가 필요하다.

로그라고 영원히 남지는 않는다.
[Kafka](https://kafka.apache.org/intro)는 읽었다고 이벤트를 지우지 않는 대신, 오래된 이벤트를 정리하는 방식을 토픽마다 `cleanup.policy`로 정한다.
기본값인 `delete`는 보관 기간이 지난 이벤트를 버리고, 이 기간을 정하는 `retention.ms`의 [기본값은 7일](https://kafka.apache.org/41/configuration/topic-configs/)이다.
그대로 두면 8일 전 계산의 버그를 고쳐도 로그만으로는 다시 계산할 수 없다.

`compact`는 기간 대신 키를 기준으로 정리해서 키마다 적어도 마지막 값은 남긴다.
그런데 주문 번호를 키로 쓰는 토픽이라면 배송지 15번 이벤트는 정리되고 72번 이벤트만 남을 수 있다.
주문별 최신 상태를 다시 읽는 데는 맞지만, 바뀐 과정을 보려는 토픽에는 맞지 않는다.

### 테이블 스냅샷과 이벤트의 차이

Iceberg 같은 테이블 포맷도 과거를 보여 준다.
테이블에 쓸 때마다 스냅샷이 생겨서, 어제 커밋한 시점의 테이블을 그대로 조회하거나 그때로 되돌릴 수 있다.
잘못된 배치가 분석 테이블을 망가뜨렸을 때 특히 쓸모가 있다.

그런데 스냅샷은 커밋한 시점의 테이블 상태이지, 주문에 일어난 일의 목록은 아니다.
한 번의 커밋에 배송지 변경 두 건이 합쳐져 들어왔다면 스냅샷에서는 마지막 주소만 보인다.
[Iceberg 문서](https://iceberg.apache.org/docs/latest/maintenance/)는 스냅샷이 계속 쌓이므로 정기적으로 만료시키라고 권하는데, 만료된 시점은 더 이상 조회할 수 없다.
**이력을 어디서 얻든 다시 읽고 복구할 수 있는 범위는 그곳에 실제로 남긴 정보와 보관 기간을 넘지 못한다.**

## 이력을 남기는 비용과 선택 기준

이력을 남기면 저장 공간이 늘고, 오래된 이력을 계속 읽을 수 있게 유지하는 일도 생긴다.

주문 이벤트에 `delivery_type` 필드를 새로 넣었다고 해보자.
지난달 이벤트에는 이 필드가 없으므로, 다시 읽는 코드는 빈 값을 어떻게 볼지 알아야 한다.
[Avro](https://avro.apache.org/docs/1.12.0/specification/)는 읽는 쪽 스키마의 새 필드에 기본값이 있으면 그 값으로 채우고, 기본값이 없으면 오류로 처리한다.
현재 상태만 저장할 때는 테이블을 한 번 고치면 끝나지만, 이력을 남기면 예전 구조도 읽을 수 있어야 한다.

이벤트 소싱이라면 이벤트가 쌓일수록 현재 상태를 구하는 비용도 커진다.
포인트 잔액처럼 한 대상에 이벤트가 1,000개 쌓였다면 잔액을 볼 때마다 1,000개를 적용해야 한다.
그래서 900번까지 적용한 잔액을 스냅샷으로 저장해 두고 그 뒤의 100개만 적용한다.
앞에서 본 테이블 스냅샷과 이름은 같지만 이쪽은 속도를 위한 사본이고, 원본은 여전히 이벤트다.
어디까지 반영했는지 알 수 있게 이벤트 번호도 함께 저장한다.

다시 계산하는 과정에도 주의할 점이 있다.
이벤트를 재생하면서 환불 요청이나 배송 알림까지 다시 나가면 안 되므로, 외부로 보내는 동작은 재생 중에 막아야 한다.

배송지처럼 개인정보가 들어 있으면 지우는 방법까지 정해 둬야 한다.
고치거나 지우지 않는 이력과, 보관할 이유가 사라지면 지워야 하는 개인정보는 서로 부딪친다.
앞의 예시가 이벤트에 주소 대신 `address_id`를 넣은 것도 이 때문이다.
[Microsoft 문서](https://learn.microsoft.com/en-us/azure/architecture/patterns/event-sourcing)가 소개하는 방법처럼 실제 주소를 별도 저장소에 두면, 주소를 지워도 배송지가 언제 바뀌었는지는 남는다.
물론 그 뒤로는 어떤 주소였는지 답할 수 없다.

| 나중에 받을 질문 | 남길 데이터 | 떠안을 비용 |
|---|---|---|
| 지금 배송지가 어디인가 | 현재 상태 | 덮어쓴 값의 소실 |
| 어제 리포트의 근거가 무엇인가 | 테이블 스냅샷 | 스냅샷 보관과 만료 관리 |
| 배송지가 언제, 어떤 순서로 바뀌었나 | CDC와 이벤트 로그 | 로그 보관, 스키마 호환 |
| 왜 바뀌었나 | 이유를 담은 업무 이벤트 | 서비스 코드 수정, 이벤트 설계 |
| 이력만으로 현재 상태를 다시 만들 수 있나 | 이벤트 소싱 | 재구성, 조회 모델, 재생 통제 |

아래로 갈수록 답할 수 있는 질문이 구체적이지만 서비스가 맡을 일도 늘어난다.
그래서 주문 시스템 전체를 한 방식으로 맞추기보다, 결제와 환불처럼 과정 자체가 업무인 부분부터 이력을 자세히 남기는 편이 낫다.

### 현재 상태만으로 충분한 데이터

상품 안내 문구나 공지사항처럼 지난 값을 물을 일이 없는 데이터는 덮어쓰면 된다.
잘못 고쳤을 때 되돌리는 것이 걱정이라면 백업으로 충분할 수도 있다.
이벤트 소싱은 더 신중해야 하는데, Microsoft 문서도 도입할 때와 걷어낼 때 모두 비용이 크고 대부분의 시스템에는 일반적인 데이터 관리 방식으로 충분하다고 말한다.

## 마무리

배송지 문의에 답하려면 새 주소와 함께 주소가 바뀐 시각과 출고된 시각이 있어야 했다.
주소가 바뀐 시각은 현재 상태를 덮어쓰면서 사라졌고, 남겨 두지 않은 과정은 나중에 도구를 바꿔도 되살릴 수 없다.
그렇다고 모든 변경을 원본으로 보관하면 옛 구조와 개인정보까지 오래 책임져야 한다.

어디까지 남길지는 아래 질문에 답하면서 좁혀 볼 수 있다.

- 이 값이 틀렸다고 할 때 무엇을 근거로 확인하는가?
- 계산 로직을 고치면 얼마나 지난 데이터까지 다시 계산해야 하는가?
- 바뀐 사실만 필요한가, 바뀐 이유도 필요한가?

---

# Reference

- [hyunsooIT(이현수), 『Apache로 읽는 데이터 기술의 지도』, 2026](https://www.linkedin.com/posts/hyunsoo-ryan-lee_%EC%B2%98%EC%9D%8C%EC%9C%BC%EB%A1%9C-%EC%95%BD-10%EB%A7%8C-%EC%9E%90-%EB%B6%84%EB%9F%89%EC%9D%98-%EC%A0%84%EC%9E%90%EC%B1%85%EC%9D%84-%EB%A7%8C%EB%93%A4%EC%97%88%EC%8A%B5%EB%8B%88%EB%8B%A4-%EA%B8%80%EB%BF%90%EB%A7%8C-%EC%95%84%EB%8B%88%EB%9D%BC-activity-7496487983059980288-cPln)
- [인프런: AI 시대, 개발자여 아키텍트로 오라!](https://www.inflearn.com/course/in-the-age-of-ai-dev)
- [Martin Fowler: Event Sourcing](https://martinfowler.com/eaaDev/EventSourcing.html)
- [Microsoft: Event Sourcing pattern](https://learn.microsoft.com/en-us/azure/architecture/patterns/event-sourcing)
- [Debezium: PostgreSQL connector](https://debezium.io/documentation/reference/stable/connectors/postgresql.html)
- [Debezium: Features](https://debezium.io/documentation/reference/stable/features.html)
- [PostgreSQL: Replication settings](https://www.postgresql.org/docs/17/runtime-config-replication.html)
- [PostgreSQL: ALTER TABLE](https://www.postgresql.org/docs/17/sql-altertable.html)
- [Apache Kafka: Introduction](https://kafka.apache.org/intro)
- [Apache Kafka: Topic configs](https://kafka.apache.org/41/configuration/topic-configs/)
- [Apache Kafka: Design](https://kafka.apache.org/41/design/design/)
- [Apache Iceberg: Maintenance](https://iceberg.apache.org/docs/latest/maintenance/)
- [Apache Avro: Specification](https://avro.apache.org/docs/1.12.0/specification/)
