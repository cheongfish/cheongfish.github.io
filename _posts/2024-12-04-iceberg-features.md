---
title: "[Iceberg] Features"
date: 2024-12-04 18:13:25 +0900
categories: [data-lakehouse, concept]
tags: [iceberg]
redirect_from:
  - /data-engineering/iceberg-features/
excerpt: "Iceberg의 특징을 간단하게 적은 글"
summary:
  - "Schema와 Partition을 바꿀 때 원본 데이터는 두고 메타데이터만 바꾼다(Evolution)."
  - "컬럼 값에서 파티션 값을 Iceberg가 만들어 내서, 사용자는 파티션 구조를 몰라도 된다(Hidden Partitioning)."
  - "매니페스트 리스트로 스캔하지 않을 파일을 건너뛰고, 작업 계획을 클라이언트에서 처리해서 중앙 메타데이터 저장소에 병목이 생기지 않는다."
  - "가장 엄격한 Serializable isolation을 제공하면서도, Optimistic Concurrency 덕분에 병렬 작업 성능이 좋다."
---

## 엄격한 격리수준에서도 느려지지 않는 병렬작업

Iceberg는 왜 많은 관심을 받고, 현대의 Data Lakehouse를 구축할 때 많이 사용될까?

![](/assets/images/posts/iceberg/features-01.png)

이 사진은 공식문서 하단에서 기본 원리를 이해하는 데 중요하다고 생각하는 특징들을 강조한 것이다.
아직은 구축해보고 테스트 단계까지만 진행했던 수준이라서 일부 특징만 적었고, 나머지 특징들은 추후 실제로 도입하고 운영할 때 소개할 예정이다.

격리수준을 엄격하게 잡으면 다른 작업자가 기다려야 해서 병렬작업이 느려지기 쉽다.
그런데 Iceberg는 가장 엄격한 격리수준을 제공하면서도 여러 작업이 서로 기다리지 않고 병렬로 돌아간다.

## Evolution

Iceberg가 출시되기 전에는 Apache Hadoop과 연계하여 Apache Hive로 데이터 웨어하우스를 구축하는 경우가 많았다.
하지만 테이블의 Schema, partition spec을 유연하게 변경하지 못하는 게 한계점으로 지적되었다.
Hive가 나왔을 땐 배치작업이 주요 흐름이었지만, 시간이 지나 실시간 처리의 중요성이 높아지면서 이 단점이 더 크게 부각되었다.

Iceberg는 스냅샷을 기준으로 메타데이터와 데이터 파일을 생성하기 때문에, 변경이 생기면 새로운 Metadata 파일로 교체하는 것으로 유연하게 변경할 수 있다.
Schema Evolution으로는 컬럼 추가, 삭제, 이름 변경, 순서 변경 등이 가능하고, Partition Evolution으로는 파티션을 나누는 기준을 바꿀 수 있다.
이때 원본 데이터를 수정하지 않고 메타데이터만 변경하여 처리한다.
테이블을 새로 만들어 데이터를 옮기지 않고, 기존 데이터 파일을 그대로 둔 채 변경한다는 점에서 진화(Evolution)라고 표현하는 것이다.
Spark SQL이라면 이렇게 쓴다.

```sql
-- 컬럼 이름 변경
ALTER TABLE prod.db.logs RENAME COLUMN msg TO message;

-- 일 단위 파티션을 시간 단위로 변경
ALTER TABLE prod.db.logs REPLACE PARTITION FIELD day(event_time) WITH hour(event_time);
```

### 컬럼 ID로 추적하는 Schema Evolution

이름을 바꿔도 옛 데이터 파일이 그대로 읽히는 건 Iceberg가 컬럼을 이름이 아니라 고유한 ID로 추적하기 때문이다.
`msg`가 3번 컬럼이었다면 `message`도 3번이라, 옛 파일의 3번 값을 읽으면 된다. 반대로 `msg`를 지우고 같은 이름으로 다시 추가하면 새 ID가 붙어서 지운 값이 되살아나지 않는다.

### 옛 파일을 남겨 두는 Partition Evolution

파티션을 바꾸면 옛 파일은 일 단위로 남고 새로 쓰는 파일만 시간 단위로 나뉜다.
Iceberg는 파티션 기준(Partition Spec)마다 계획을 따로 세워서 두 방식이 섞여 있어도 쿼리를 고칠 필요가 없다. 다만 옛 데이터까지 시간 단위로 건너뛰고 싶다면 파일을 다시 써야 한다.

## Hidden Partitioning

Hive에서 파티션을 지정하게 되면 디렉토리가 생긴다.
작업할 때 이 디렉토리 안에 숨겨진 데이터 파일을 찾아야 하기 때문에, 테이블이 많고 파티션 깊이가 깊어지면 성능이 떨어질 수 있다.

![hive](/assets/images/posts/iceberg/features-02.png)

반면에 Iceberg는 파티션 정보를 디렉토리 대신 Metadata에서 찾는다.
Partition Spec이 Metadata의 key로 명시되어 있고, 이 정보를 보고 컬럼 값에서 파티션 값을 직접 만들어 낸다.
예를 들어 `day(event_time)`으로 파티션을 지정하면 데이터를 쓸 때 날짜 파티션 컬럼을 따로 채우지 않아도 되고, 읽을 때도 `event_time` 조건만 걸면 필요 없는 파티션은 알아서 건너뛴다.

```sql
CREATE TABLE prod.db.logs (event_time timestamp, level string, msg string)
USING iceberg
PARTITIONED BY (day(event_time), level);

-- 날짜 컬럼이 없어도 12월 1일 파티션만 읽는다
SELECT level, msg FROM prod.db.logs
WHERE event_time >= '2024-12-01 10:00:00' AND event_time < '2024-12-01 12:00:00';
```

Hive였다면 `event_date` 같은 컬럼을 따로 만들어 채우고, 쿼리에도 `event_date = '2024-12-01'`을 함께 적어야 한다. 이 조건을 빠뜨려도 에러가 나지 않고 전체 파티션을 읽어서 느려질 뿐이라 알아채기 어렵다.
사용자가 파티션 구조를 몰라도 되게 숨겨주기 때문에 Hidden Partitioning이라고 한다.

아래는 실제 테이블의 Partition Spec이다. 여기서는 값을 바꾸지 않는 `identity` 변환을 썼고, 위의 예시처럼 만들었다면 `transform` 자리에 `day`가 들어간다.

![](/assets/images/posts/iceberg/features-03.png)

## Speed and Scale

Iceberg는 매니페스트 리스트를 활용하기 때문에 작업 계획을 세울 때 파티션 수(n)만큼 디렉토리를 조회하는 O(n) 호출을 하지 않는다.
스캔 대상이 아닌 파일은 건너뛰어서 작업 크기에 관계없이 효율적인 처리가 가능하다.
어떻게 건너뛰는지는 Mechanism 글의 3단계에 정리했다.

작업 계획은 주로 클라이언트에서 처리되기 때문에 중앙 메타데이터 저장소의 병목 현상이 발생하지 않는다.
메타데이터는 비용 기반 최적화 정보를 포함하며, 다양한 쿼리 엔진과 호환이 가능하다.

## Isolation and Concurrency

![](/assets/images/posts/iceberg/features-04.png)

Serializable isolation은 RDBMS에서 ACID(트랜잭션의 4요소)를 보장하기 위한 가장 엄격한 격리수준이다.
동시에 실행한 트랜잭션도 하나씩 차례로 실행한 것과 같은 결과가 나오도록 보장한다.
이 방식으로 트랜잭션을 격리하면 데이터를 일관적이고 안정적으로 저장할 수 있다.
하지만 이걸 잠금으로 구현하면 어떤 작업자가 트랜잭션을 처리하는 동안 같은 데이터를 쓰려는 다른 작업자는 기다려야 하기 때문에, 병렬작업이 어려워지고 성능저하로 이어질 수 있다.

Iceberg는 이 직렬화 가능한 격리 수준을 제공한다. `DELETE`, `UPDATE`, `MERGE`에는 기본으로 적용되고, 테이블 속성(`write.merge.isolation-level` 등)에서 더 느슨한 `snapshot`으로 낮출 수도 있다.
읽기 작업은 항상 커밋된 스냅샷만을 사용하고, 쓰기 작업은 파일을 추가하고 제거하는 작업을 하나의 연산으로 처리하는 방식으로 구현한다.

Iceberg가 격리수준을 엄격하게 가져가면서도 높은 성능을 발휘할 수 있는 이유는 Optimistic Concurrency(낙관적 동시성 제어)를 채택하기 때문이다.
쓰기 작업은 다른 작업자가 없다고 가정하고 새로운 메타데이터를 만든 뒤, 커밋할 때 기존 메타데이터 파일과 한 번에 교체한다.
읽기 작업도 잠금 없이 커밋된 스냅샷만 보기 때문에, 서로 기다리지 않고 병렬로 작업하면서 높은 성능을 발휘할 수 있다.

### 커밋 충돌과 재시도

새 메타데이터를 만드는 사이에 다른 작업자가 먼저 커밋했다면 교체가 실패하고, 바뀐 테이블 상태를 기준으로 다시 시도한다.

```mermaid
sequenceDiagram
  participant A as 작업자 A
  participant C as Catalog
  participant B as 작업자 B
  A->>C: 현재 메타데이터 확인 (v1)
  B->>C: 현재 메타데이터 확인 (v1)
  A->>C: v1을 v2로 교체
  C-->>A: 성공
  B->>C: v1을 v2'로 교체
  C-->>B: 실패 (현재는 v2)
  B->>B: v2에서도 작업이 유효한지 확인
  B->>C: v2를 v3으로 교체
  C-->>B: 성공
```

다시 시도한다고 늘 성공하지는 않는다. B가 새 파일을 추가만 했다면 v2 위에 그대로 얹으면 된다.
하지만 B가 파일 두 개를 하나로 합치는 컴팩션을 했는데 A가 그중 하나를 지웠다면, B의 작업은 전제가 깨져서 실패한다.
재시도 횟수는 기본 4번(`commit.retry.num-retries`)이다. 같은 파티션을 고치는 작업이 겹쳐서 자꾸 실패한다면 횟수를 늘리기보다 작업 시간을 떼어 놓거나 고치는 범위를 나누는 편이 낫다.

## 마무리

여기서 본 Iceberg의 장점은 대부분 메타데이터를 다루는 방식에서 나온다.
스키마나 파티션이 바뀌면 메타데이터만 변경하고, 파티션 값도 메타데이터를 보고 만들어 내며, 커밋할 때도 메타데이터 파일을 교체하기 때문에 읽고 쓰는 동안 테이블을 잠그지 않는다.
그래서 테이블 구조가 자주 바뀌거나 여러 작업을 병렬로 돌려야 하는 환경이라면 이런 장점이 잘 드러난다.

다만 충돌이 아예 없는 건 아니라서, 다른 작업자가 먼저 커밋했다면 바뀐 상태를 기준으로 다시 시도해야 하고, 같은 파일을 고친 작업이라면 실패할 수도 있다.

---

# Reference

- <https://iceberg.apache.org/docs/nightly/>
- <https://mangkyu.tistory.com/299>
- <https://tech.kakao.com/posts/656>
- [https://developers-haven.tistory.com/50](https://developers-haven.tistory.com/50)
- [Iceberg Docs: Evolution](https://iceberg.apache.org/docs/latest/evolution/)
- [Iceberg Docs: Partitioning](https://iceberg.apache.org/docs/latest/partitioning/)
- [Iceberg Docs: Reliability](https://iceberg.apache.org/docs/latest/reliability/)
- [Iceberg Docs: Configuration](https://iceberg.apache.org/docs/latest/configuration/)
- [Iceberg Docs: Spark DDL](https://iceberg.apache.org/docs/latest/spark-ddl/)
