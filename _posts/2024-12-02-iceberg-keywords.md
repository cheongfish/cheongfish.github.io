---
title: "[Iceberg] Keywords"
date: 2024-12-02 18:28:13 +0900
categories: [data-lakehouse, concept]
tags: [iceberg]
redirect_from:
  - /data-engineering/iceberg-keywords/
excerpt: "Iceberg의 동작원리를 이해하기 위한 핵심 단어에 대한 설명을 적은 글"
summary:
  - "Snapshot은 테이블의 특정 시점 상태를 저장하고, 데이터가 바뀔 때마다 새로 생긴다."
  - "테이블 상태는 Table Metadata(.json)가 관리하고, 스냅샷, 스키마, 파티션 정보와 변경 이력이 여기 들어 있다."
  - "데이터 파일의 경로, 크기, 파티션, Row 개수, 통계정보는 Manifest File(.avro)에 있다."
  - "Manifest File List(.avro)는 특정 Snapshot이 참조하는 Manifest File 목록과 파티션 요약정보를 담는다."
---

## 이름만으로는 헷갈리는 네 단어

Iceberg에는 중요한 단어들이 많다.
하지만 원리를 이해하는 데는 아래 네 단어만 알아도 큰 무리가 없기 때문에, 정말 중요하다고 생각되는 개념만 선별해서 적었다.
이 단어들은 다음 글인 Mechanism에서 쿼리 엔진이 읽는 순서대로 다시 나온다.

Iceberg에서는 데이터를 바꿀 때와 스키마만 바꿀 때 새로 생기는 것이 다르다.
네 단어가 서로 무엇을 가리키는지 모르면 이 차이부터 헷갈리기 쉽다.

## 1. Snapshot

Snapshot은 테이블의 특정 시점의 상태를 가리킨다.
Snapshot이 직접 갖고 있는 것은 자신의 ID, 바로 앞 Snapshot의 ID, 생성 시각, Manifest File List의 경로 등이다.
데이터 파일의 경로나 통계정보는 여기에 없고, Manifest File List를 거쳐 Manifest File까지 내려가야 나온다.

데이터 변경 작업(Insert, Update, Delete)이 발생할 때마다 Snapshot과 Table Metadata 파일이 새로 생성된다.
반면 스키마나 파티션 방식만 변경할 때는 Snapshot은 그대로이고 Table Metadata 파일만 새로 만들어진다.
예를 들어 Snapshot이 3개인 테이블에 `ALTER TABLE ... ADD COLUMN`을 실행하면, Snapshot은 여전히 3개인데 Table Metadata 파일은 하나 늘어난다.

데이터의 버전 관리와 복원, 무결성을 보장하는 단위라서 Iceberg의 핵심 기능을 구현하는 데 반드시 필요한 요소이다.

### Snapshot in Trino

Trino에서 Iceberg Catalog에 포함된 테이블에 대해 Snapshot을 조회하는 쿼리를 질의한 사진이다.
`$snapshots` 테이블에서 Snapshot들의 정보를 확인할 수 있다. ([Trino-Docs](https://trino.io/docs/current/connector/iceberg.html#snapshots-table))

```sql
select * from {Iceberg_catalog}.{Schema}."${Table}$snapshots"
```

![](/assets/images/posts/iceberg/keywords-01.png)

`parent_id`를 따라가면 어떤 Snapshot 다음에 생긴 것인지 알 수 있고, `manifest_list`에는 그 Snapshot이 읽을 Manifest File List의 경로가 적혀 있다.

## 2. Table Metadata (.json)

Iceberg 테이블은 metadata.json 파일로 테이블의 상태를 관리하며, 이런 정보들을 포함한다.

* 스냅샷 정보, 스키마, 파티션 정보
* 테이블 변경 이력(스키마 변경, 파티션 추가 등)

![](/assets/images/posts/iceberg/keywords-02.png)

`current-snapshot-id`가 지금 테이블이 보고 있는 Snapshot이고, 아래 `snapshots`에는 아직 지우지 않은 이전 Snapshot들도 함께 들어 있다.
예전 Snapshot으로 되돌릴 수 있는 것도 이 목록이 남아 있기 때문이다.

## 3. Manifest File (.avro)

데이터의 메타데이터를 포함하고 있으며, 데이터의 물리적 상태를 표현한다.

* 데이터 파일의 경로 및 크기, 파티션 정보
* 데이터 파일에 저장된 Row 개수, 통계정보
* 변경된 데이터 파일의 세부 정보

![](/assets/images/posts/iceberg/keywords-03.png)

## 4. Manifest File List (.avro)

특정 Snapshot이 참조하는 모든 Manifest File의 목록을 포함하는 메타데이터 파일이다.
각 Manifest File의 경로와 그 파일을 추가한 Snapshot의 ID(`added_snapshot_id`)를 저장하며, 추가되거나 삭제된 파일 수와 파티션 요약정보도 포함된다.

![](/assets/images/posts/iceberg/keywords-04.png)

사진은 Snapshot `7434727089168052553`의 Manifest File List인데, 세 항목의 `added_snapshot_id`가 모두 다르다.
첫 번째 Manifest File만 이번 Snapshot에서 새로 추가했고, 나머지 둘은 이전 Snapshot이 만든 것을 그대로 다시 가리킨다.

```text
Snapshot 7434727089168052553
└─ Manifest File List
   ├─ cf17970e...-m0.avro   added_snapshot_id 7434727089168052553  (이번에 추가)
   ├─ b3b97696...-m0.avro   added_snapshot_id 4734100344311219389  (재사용)
   └─ e7c12dca...-m0.avro   added_snapshot_id 393115915998815240   (재사용)
```

그래서 데이터를 조금 추가할 때 테이블 전체를 복사하지 않아도 새 Snapshot을 만들 수 있다.

## Snapshot이 쌓일 때의 정리 작업

새 Snapshot을 가볍게 만들 수 있는 대신, 이전 Snapshot이 가리키는 파일은 지금 테이블에서 쓰지 않더라도 지울 수 없다.
데이터를 계속 고치면 저장 공간과 Table Metadata 파일이 함께 커지기 때문에, 공식문서에서는 오래된 Snapshot을 주기적으로 만료시키라고 권한다.

```sql
CALL {Iceberg_catalog}.system.expire_snapshots(
    table       => '{Schema}.{Table}',
    older_than  => TIMESTAMP '2024-11-25 00:00:00',
    retain_last => 10
);
```

Spark에서 실행하는 예시이다. 지정한 시각보다 오래된 Snapshot을 지우되, 최근 10개는 시각과 관계없이 남긴다.
만료된 Snapshot으로는 되돌릴 수 없으니, 문제를 발견하고 복원하기까지 며칠이 필요한지를 먼저 정하고 그보다 길게 잡아야 한다.

## 마무리

네 단어는 따로 외우기보다 무엇이 무엇을 가리키는지로 보면 이해하기 쉽다.
Table Metadata에는 스냅샷 정보가 있고, 그 Snapshot이 참조하는 Manifest File은 Manifest File List에 적혀 있으며, Manifest File에는 데이터 파일의 경로와 통계정보가 들어 있다.
데이터가 변경될 때마다 Snapshot이 새로 생기기 때문에 버전을 관리하고 복원하는 것도 이 연결 위에서 이루어진다.
스키마만 바꿨을 때 Snapshot이 늘지 않는 것도, 가리키는 데이터 파일이 그대로이기 때문이다.

이 관계만 알고 있으면 다음 글인 Mechanism에서 쿼리 엔진이 데이터 파일까지 찾아가는 과정을 따라가기 어렵지 않다.

---

# Reference

- [Iceberg Table Spec](https://iceberg.apache.org/spec/)
- [Iceberg Docs: Maintenance](https://iceberg.apache.org/docs/latest/maintenance/)
- [Iceberg Docs: Spark Procedures](https://iceberg.apache.org/docs/latest/spark-procedures/)
- [Trino Docs: Iceberg connector](https://trino.io/docs/current/connector/iceberg.html)
