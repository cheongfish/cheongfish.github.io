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

Snapshot은 테이블의 특정 시점의 상태를 저장하며, 파일 경로, 파티션 정보, 통계 정보를 표현한다.
데이터 변경 작업(Insert, Update, Delete)이 발생할 때마다 새로 생성된다.
반면 스키마나 파티션 방식만 변경할 때는 Snapshot 대신 새로운 Table Metadata 파일이 만들어진다.
데이터의 버전 관리와 복원, 무결성을 보장하는 단위라서 Iceberg의 핵심 기능을 구현하는 데 반드시 필요한 요소이다.

### Snapshot in Trino

Trino에서 Iceberg Catalog에 포함된 테이블에 대해 Snapshot을 조회하는 쿼리를 질의한 사진이다.
`$snapshots` 테이블에서 Snapshot들의 정보를 확인할 수 있다. ([Trino-Docs](https://trino.io/docs/current/connector/iceberg.html#snapshots-table))

```sql
select * from {Iceberg_catalog}.{Schema}."${Table}$snapshots"
```

![](/assets/images/posts/iceberg/keywords-01.png)

## 2. Table Metadata (.json)

Iceberg 테이블은 metadata.json 파일로 테이블의 상태를 관리하며, 이런 정보들을 포함한다.

* 스냅샷 정보, 스키마, 파티션 정보
* 테이블 변경 이력(스키마 변경, 파티션 추가 등)

![](/assets/images/posts/iceberg/keywords-02.png)

## 3. Manifest File (.avro)

데이터의 메타데이터를 포함하고 있으며, 데이터의 물리적 상태를 표현한다.

* 데이터 파일의 경로 및 크기, 파티션 정보
* 데이터 파일에 저장된 Row 개수, 통계정보
* 변경된 데이터 파일의 세부 정보

![](/assets/images/posts/iceberg/keywords-03.png)

## 4. Manifest File List (.avro)

특정 Snapshot이 참조하는 모든 Manifest File의 목록을 포함하는 메타데이터 파일이다.
각 Manifest File의 경로와 ID를 저장하며, 데이터 변경정보와 파티션 요약정보도 포함된다.

![](/assets/images/posts/iceberg/keywords-04.png)

## 마무리

네 단어는 따로 외우기보다 무엇이 무엇을 가리키는지로 보면 이해하기 쉽다.
Table Metadata에는 스냅샷 정보가 있고, Snapshot이 참조하는 Manifest File은 Manifest File List에 적혀 있으며, Manifest File에는 데이터 파일의 경로와 통계정보가 들어 있다.
데이터가 변경될 때마다 Snapshot이 새로 생기기 때문에 버전을 관리하고 복원하는 것도 이 연결 위에서 이루어진다.

이 관계만 알고 있으면 다음 글인 Mechanism에서 쿼리 엔진이 데이터 파일까지 찾아가는 과정을 따라가기 어렵지 않다.
