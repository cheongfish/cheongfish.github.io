---
title: "[Data] 주문 취소 한 건으로 알아보는 읽기 비용과 쓰기 비용"
date: 2026-12-31 20:30:00 +0900
categories: [data-lakehouse, concept]
tags: [data-engineering, columnar-storage, copy-on-write, merge-on-read, pre-aggregation]
excerpt: "저장 방향, 병합 시점, 사전 집계가 읽기를 빠르게 만드는 대신 어떤 비용을 남기는지 주문 취소 한 건을 따라가며 정리한 글"
summary:
  - "컬럼 저장은 일부 컬럼만 읽는 집계에 유리하고, 행 저장은 주문 한 건을 통째로 다룰 때 유리하다."
  - "Copy-on-Write는 변경을 쓸 때 병합하고, Merge-on-Read는 읽을 때 병합한다."
  - "집계 테이블과 역색인은 정해진 질문에 빠르게 답하지만, 원본이 바뀌면 따로 갱신해야 한다."
  - "읽는 횟수, 바뀌는 횟수, 질문이 고정된 정도를 보고 비용을 낼 시점을 고른다."
---

## 빨라진 매출 화면에 남은 취소 주문

쇼핑몰에 지역별 매출을 보여 주는 화면이 있다고 해보자.
주문이 쌓이면서 화면이 느려지자, 지역별 합계를 미리 계산해 두고 그 결과만 읽도록 바꿨다.
화면은 빨라졌는데, 조금 전에 취소된 30,000원짜리 주문이 매출에 그대로 들어 있다.

취소를 바로 반영하면 될 것 같지만 그것도 공짜는 아니다.
분석용 파일에서는 주문 한 건의 상태를 바꾸려고 그 주문이 든 파일을 통째로 다시 쓰기도 한다.
화면이 빨라지면서 줄어든 일이 어디로 옮겨 갔는지 알아야, 취소 주문이 남은 이유도 찾을 수 있다.

## 행 저장과 컬럼 저장의 읽기 범위

주문 테이블 `orders`에 주문 번호, 고객, 지역, 상품명, 금액, 상태, 주문 시각이 들어 있다.
매출 화면은 이 테이블에 다음 쿼리를 보낸다.

```sql
SELECT region, SUM(amount)
FROM orders
WHERE status <> 'CANCELLED'
GROUP BY region;
```

이 쿼리에 필요한 컬럼은 일곱 개 중 지역, 금액, 상태 세 개뿐이다.
그런데 주문 한 건의 값을 모두 붙여 저장하는 행 저장에서는 고객과 상품명까지 함께 읽게 된다.
반면 컬럼 저장은 같은 컬럼의 값끼리 모아 두기 때문에 필요한 세 컬럼만 골라 읽을 수 있다.
대표적인 컬럼형 파일인 [Parquet](https://parquet.apache.org/docs/file-format/)는 각 컬럼 조각의 위치를 파일 메타데이터에 적어 두고, 읽는 쪽은 그 위치를 보고 필요한 조각을 찾아간다.

컬럼 저장은 저장 공간도 아껴 준다.
비슷한 값이 한곳에 모이면 압축이 잘 되기 때문이다.
그래서 읽기가 빨라지면 저장 공간이 늘어난다고 단순하게 말하기는 어렵다.

대신 주문 한 건을 통째로 다룰 때 불리하다.
주문 상세 화면을 열려면 여러 컬럼 조각에 흩어진 값을 다시 모아야 하고, 새 주문을 쓸 때도 값을 컬럼별로 나눠 담아야 한다.
주문이 들어올 때마다 한 건씩 주고받는 메시지에 Avro 같은 행 저장 포맷을 쓰고, 분석용으로 쌓을 때 Parquet로 바꾸는 구성이 흔한 것도 이 때문이다.
**저장 방향은 한 번에 많은 주문의 일부 컬럼을 읽는지, 주문 한 건의 전체 컬럼을 읽는지에 맞춰 고른다.**

컬럼 저장으로 매출 집계는 가벼워졌지만, 이미 써 둔 파일 안에서 주문 한 건의 상태만 바꾸는 문제가 남는다.

## Copy-on-Write와 Merge-on-Read의 병합 시점

데이터 레이크의 테이블은 여러 데이터 파일로 이루어진다.
주문 하나가 취소되면 기존 파일과 바뀐 내용을 언젠가는 합쳐야 하는데, 합치는 시점에 따라 두 방식으로 나뉜다.

```mermaid
flowchart TB
    X["주문 취소"] --> A["Copy-on-Write"]
    X --> B["Merge-on-Read"]
    A --> A1["쓸 때<br/>파일을 새로 씀"]
    A1 --> A2["읽을 때<br/>새 파일만 읽음"]
    B --> B1["쓸 때<br/>변경분만 기록"]
    B1 --> B2["읽을 때<br/>변경분과 합침"]
    B2 --> B3["주기적 컴팩션<br/>파일로 합침"]
```

Copy-on-Write(CoW)는 취소를 쓰는 순간에 합친다.
취소된 주문이 든 파일을 읽어 상태를 바꾸고 새 파일로 쓰기 때문에, 그 파일에 든 나머지 주문도 함께 다시 쓰인다.
쓰기는 무겁지만 읽는 쪽은 합칠 것이 없는 파일을 바로 읽는다.

Merge-on-Read(MoR)는 이 일을 미룬다.
취소 내용만 따로 기록해 두고, 읽을 때 기존 파일과 합쳐서 최신 상태를 만든다.
[Hudi 문서](https://hudi.apache.org/docs/table_types/)도 CoW는 쓰기 지연이 크고 조회 지연이 작으며, MoR은 그 반대라고 비교한다.

다만 변경분이 계속 쌓이면 읽을 때마다 합칠 양도 늘어난다.
그래서 Hudi의 MoR 테이블은 변경분을 기존 파일에 주기적으로 합치는 [컴팩션](https://hudi.apache.org/docs/compaction/)을 한다.
MoR을 골라도 파일을 다시 쓰는 일이 없어지지는 않고, 취소를 처리하는 순간에서 뒤로 옮겨질 뿐이다.
**CoW는 병합 비용을 쓰는 쪽이 내고, MoR은 읽는 쪽과 컴팩션 작업이 나눠 낸다.**

### 취소 한 건에 다시 쓰는 데이터의 양

두 방식의 차이는 같은 취소를 각각 반영해 보면 숫자로 드러난다.
[Iceberg](https://iceberg.apache.org/docs/latest/configuration/)는 삭제, 수정, 병합 명령마다 방식을 따로 정할 수 있고, 기본값은 모두 CoW다.

```sql
ALTER TABLE lake.db.orders SET TBLPROPERTIES (
    'write.update.mode' = 'merge-on-read',
    'write.delete.mode' = 'merge-on-read',
    'write.merge.mode'  = 'merge-on-read'
);
```

주문 400만 건을 파일 4개(합계 47.4MB)에 나눠 담고, Spark 3.5와 Iceberg 1.10에서 `UPDATE`로 주문을 취소하면 새로 쓴 파일의 크기는 이렇게 나온다.

| 취소한 주문 | Copy-on-Write | Merge-on-Read |
|---|---|---|
| 1건 | 11.8MB, 100만 건 | 3.5KB |
| 4건, 파일마다 1건씩 | 47.4MB, 400만 건 | 14.1KB |

CoW는 취소가 한 건이어도 그 주문과 같은 파일에 든 100만 건을 함께 다시 쓴다.
네 건이 파일마다 하나씩 흩어져 있으면 테이블 전체를 다시 쓰게 된다.
그래서 CoW의 쓰기 비용은 취소 건수보다 취소가 걸친 파일 수를 따라간다. 최근 주문만 취소되고 파일이 날짜별로 나뉘어 있다면, 건수가 많아도 다시 쓰는 파일은 적다.

MoR은 취소 한 건에 몇 KB만 쓰지만 작은 파일이 남는다.
같은 테이블에서 한 건씩 20번 더 취소하면, 모두 25건을 취소하는 동안 데이터 파일이 4개에서 29개로 늘어난다.
이걸 컴팩션으로 합치면 47.4MB를 다시 읽고 쓰게 되니, 미뤄 둔 비용이 이때 나온다.

### 컴팩션 시점의 판단 기준

하루에 한 번 취소를 모아서 반영하고 종일 조회만 한다면 CoW가 단순하다.
취소와 상태 변경이 수시로 들어온다면 MoR이 맞을 수 있지만, 컴팩션을 언제 돌릴지까지 함께 정해야 한다.

먼저 커밋 횟수로 파일이 늘어나는 속도를 어림한다.
취소를 1분마다 반영하면 하루에 1,440번 커밋하고, 한 번에 작은 파일이 적어도 하나씩 생기니 하루에 1,440개가 넘는다.
실제로 얼마나 쌓였는지는 Iceberg의 `files` 메타데이터 테이블에서 확인한다.

```sql
SELECT content, COUNT(*) AS files, SUM(record_count) AS records
FROM lake.db.orders.files
GROUP BY content;
-- content 0: 데이터 파일, 1: 위치로 지정한 삭제, 2: 값으로 지정한 삭제
```

데이터 파일 수와 삭제 기록이 늘어날 때 매출 쿼리의 응답 시간을 함께 기록해 두면, 허용할 수 있는 시간을 넘기기 전의 파일 수가 컴팩션을 돌릴 기준이 된다.

```sql
CALL lake.system.rewrite_data_files(table => 'db.orders');
```

[기본 설정](https://iceberg.apache.org/docs/latest/spark-procedures/)에서는 함께 합칠 파일이 5개 이상 모이거나, 한 파일에서 삭제된 행이 30%를 넘은 경우 등을 다시 쓸 대상으로 고른다.
컴팩션이 도는 동안 같은 파일의 주문이 또 취소되면 [커밋이 충돌](https://iceberg.apache.org/docs/latest/reliability/)할 수 있으니, 취소가 적은 시간에 돌리거나 이미 지난 날짜의 파티션부터 처리한다.

## 사전 집계와 역색인의 유지 비용

여기까지는 주문 원본을 어떻게 저장하고 고칠지의 문제였다.
원본을 읽는 양 자체를 더 줄이려면 자주 묻는 질문에 맞춘 구조를 하나 더 만들어 둔다.

```mermaid
flowchart TB
    O["주문 원본"] --> S["집계 테이블"]
    O --> I["검색 색인"]
    S --> S1["지역별 매출"]
    I --> I1["상품명 검색"]
```

두 구조는 답하는 질문이 다르지만, 원본에서 만들어 낸 사본이라 취소가 생기면 둘 다 원본과 어긋날 수 있다.

### 집계 테이블의 갱신 시점과 잃어버린 상세 정보

지역별 매출을 미리 더해 두면, 화면은 주문을 전부 훑지 않고 지역 수만큼의 행만 읽는다.
PostgreSQL에서는 구체화 뷰(Materialized View)로 이런 테이블을 만들 수 있다.

```sql
CREATE MATERIALIZED VIEW sales_by_region AS
SELECT region, SUM(amount) AS total
FROM orders
WHERE status <> 'CANCELLED'
GROUP BY region;
```

도입부의 화면에 취소 주문이 남아 있던 이유가 여기에 있다.
원본의 상태를 바꿔도 구체화 뷰는 따라 바뀌지 않고, `REFRESH MATERIALIZED VIEW`를 실행해야 새 결과가 들어간다.
이 명령은 [뷰의 내용 전체를 교체](https://www.postgresql.org/docs/current/sql-refreshmaterializedview.html)하므로, 취소 한 건 때문에 전체 합계를 다시 구하게 된다.
갱신하는 동안에는 이 뷰를 읽는 쿼리도 기다려야 한다.
화면을 계속 보여 줘야 한다면 뷰에 고유 인덱스를 만들고 `CONCURRENTLY`를 붙인다.

```sql
CREATE UNIQUE INDEX ON sales_by_region (region);
REFRESH MATERIALIZED VIEW CONCURRENTLY sales_by_region;
```

이렇게 하면 갱신 중에도 이전 결과를 읽을 수 있지만, 전체 합계를 다시 구하는 일은 그대로다.
자주 갱신하면 화면은 최신에 가까워지지만 미리 계산해서 아낀 비용이 도로 늘어난다.

집계하면서 사라지는 정보도 있다.
`sales_by_region`에는 지역별 합계만 있어서, 같은 매출을 상품별로 보고 싶어지면 답할 수 없다.
Druid는 적재할 때 여러 행을 미리 합치는 롤업을 지원하는데, [문서](https://druid.apache.org/docs/latest/ingestion/rollup/)에서 저장량이 줄어드는 대신 개별 이벤트를 조회할 수 없게 된다고 설명한다.
그렇다고 상품, 날짜, 고객 등급까지 가능한 조합을 전부 계산해 두면 이번에는 저장 공간과 생성 시간이 늘어난다.

### 역색인의 쓰기 부담

상품명에 "이어폰"이 들어간 주문을 찾는 일에는 집계 테이블이 도움이 되지 않는다.
`LIKE '%이어폰%'`은 데이터가 늘수록 느려지기 쉬워서, 이런 검색에는 단어마다 그 단어가 나온 주문의 목록을 만들어 둔 역색인을 쓴다.
검색할 때 할 일을 주문을 저장할 때 미리 해 두는 구조다.

그만큼 주문이 들어올 때마다 상품명을 단어로 나누고 목록에 추가해야 한다.
검색 결과에서 취소 주문을 빼려고 색인에 상태까지 넣었다면, 취소도 색인에 반영해야 한다.
일반 DB 인덱스도 마찬가지여서, [PostgreSQL 문서](https://www.postgresql.org/docs/current/indexes-intro.html)는 인덱스를 테이블과 맞춰 두는 일이 쓰기 작업에 부담을 더하니 거의 쓰지 않는 인덱스는 지우라고 한다.
**미리 만들어 둔 구조는 정해 둔 질문에만 빠르게 답하고, 그 질문이 쓰이지 않게 된 뒤에도 유지 비용은 계속 나간다.**

## 읽기 빈도와 변경 빈도에 따른 선택 기준

미리 한 일이 이득이 되려면 그 결과를 여러 번 읽어야 한다.
하루에 한 번 보는 리포트를 위해 1분마다 집계를 갱신한다면, 갱신 결과 대부분은 아무도 읽지 않고 버려진다.
그래서 선택할 때는 읽는 횟수와 바뀌는 횟수를 함께 놓고 본다.

| 주문 데이터의 상황 | 검토할 방식 | 감수할 비용 |
|---|---|---|
| 많은 주문의 일부 컬럼만 집계 | 컬럼 저장 | 한 건 단위 읽기와 쓰기 |
| 조회가 많고 취소는 모아서 반영 | Copy-on-Write | 파일을 다시 쓰는 시간 |
| 취소와 상태 변경이 수시로 발생 | Merge-on-Read | 읽을 때의 병합, 컴팩션 운영 |
| 같은 조건의 합계를 반복 조회 | 사전 집계 | 갱신 전의 오차, 사라진 상세 정보 |
| 상품명으로 주문 검색 | 역색인 | 색인 저장 공간과 쓰기 부담 |

여러 방식을 함께 쓸 수도 있다.
주문 원본은 컬럼 저장으로 남기고, 자주 보는 지역별 매출만 집계 테이블로 두는 식이다.
원본이 있으면 새로운 질문이 생겼을 때 느리더라도 답을 구할 수 있고, 집계가 틀렸을 때 다시 만들 수도 있다.

### 미리 계산하지 않는 편이 나은 경우

분석 조건이 매번 바뀌는 탐색에는 사전 집계가 맞지 않는다.
오늘은 지역별, 내일은 상품과 시간대별로 묻는다면 집계를 만드는 속도가 질문을 따라가지 못한다.
이때는 상세 데이터를 컬럼 저장으로 두고 그때그때 계산하는 편이 낫다.

원본을 바로 조회해도 충분히 빠르다면 구조를 더 만들 이유가 없다.
집계 테이블 하나에는 갱신 작업, 실패했을 때의 재실행, 원본과 값이 맞는지 확인하는 일이 따라온다.
조회가 느려진 뒤에 추가해도 늦지 않고, 그때는 어떤 질문이 반복되는지도 알 수 있다.

## 마무리

매출 화면에 취소 주문이 남은 것은 읽을 때 하던 계산을 갱신 시점으로 옮겨 놓고, 그 갱신을 언제 할지는 정하지 않았기 때문이다.
취소가 10분쯤 늦게 보여도 되는 화면이라면 그 안에 끝나도록 갱신 주기를 잡으면 되고, 바로 보여야 한다면 미리 계산하는 방식부터 다시 골라야 한다.
읽기를 빠르게 할 방법을 찾고 있다면, 도입하기 전에 아래 질문에 답해 보면 좋다.

- 미리 만든 결과를 다음 갱신 전까지 몇 번이나 읽는가?
- 원본 한 건이 바뀌면 무엇을 다시 써야 하는가?
- 지금 버리는 상세 정보를 나중에 다시 물을 일이 있는가?

---

# Reference

- [hyunsooIT(이현수), 『Apache로 읽는 데이터 기술의 지도』, 2026](https://www.linkedin.com/posts/hyunsoo-ryan-lee_%EC%B2%98%EC%9D%8C%EC%9C%BC%EB%A1%9C-%EC%95%BD-10%EB%A7%8C-%EC%9E%90-%EB%B6%84%EB%9F%89%EC%9D%98-%EC%A0%84%EC%9E%90%EC%B1%85%EC%9D%84-%EB%A7%8C%EB%93%A4%EC%97%88%EC%8A%B5%EB%8B%88%EB%8B%A4-%EA%B8%80%EB%BF%90%EB%A7%8C-%EC%95%84%EB%8B%88%EB%9D%BC-activity-7496487983059980288-cPln)
- [Apache Parquet: File Format](https://parquet.apache.org/docs/file-format/)
- [Apache Hudi: Table & Query Types](https://hudi.apache.org/docs/table_types/)
- [Apache Hudi: Compaction](https://hudi.apache.org/docs/compaction/)
- [Apache Iceberg: Configuration](https://iceberg.apache.org/docs/latest/configuration/)
- [Apache Iceberg: Reliability](https://iceberg.apache.org/docs/latest/reliability/)
- [Apache Iceberg: Spark Procedures](https://iceberg.apache.org/docs/latest/spark-procedures/)
- [PostgreSQL: REFRESH MATERIALIZED VIEW](https://www.postgresql.org/docs/current/sql-refreshmaterializedview.html)
- [PostgreSQL: Materialized Views](https://www.postgresql.org/docs/current/rules-materializedviews.html)
- [PostgreSQL: Indexes Introduction](https://www.postgresql.org/docs/current/indexes-intro.html)
- [Apache Druid: Data rollup](https://druid.apache.org/docs/latest/ingestion/rollup/)
