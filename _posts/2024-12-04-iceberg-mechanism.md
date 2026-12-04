---
title: "[Iceberg] Mechanism"
date: 2024-12-04 08:45:56 +0900
categories: [data-engineering]
tags: [iceberg]
excerpt: "Iceberg에서 Select쿼리를 질의하면 어떤 원리로 동작하는지 적은 글"
---

# Iceberg Series Contents
* [Overview]({% post_url 2024-12-02-iceberg-overview %})
* [Keywords]({% post_url 2024-12-02-iceberg-keywords %})

---
이번 글에선 Iceberg의 작동 원리에 대해서 설명할 것이다.
Keyword에 대한 글을 보지 않았다면 이해하는데 어려울 수 있으니, 위에 있는 글을 보고 오는 것을 추천한다.
가장 간단한 쿼리를 질의 했을 때 동작원리를 설명하였지만, 다른 조건이 추가됐을 때(스키마 변화, 파티션 변화, 조건절 추가 등등)의 원리도 크게 벗어나지 않기 때문에, 본문에 쓰인 내용을 잘 이해한다면 다양한 상황에서 동작원리도 쉽게 이해할 수 있을 것이다.

---
![](/assets/images/posts/iceberg/mechanism-01.png)
계층은 크게 Catalog, Metadata layer, Data layer 세가지로 구분되어 있다.

## Catalog
여러 데이터 처리 엔진과 통합을 가능하게 하는 중앙 관리 허브역할을 하며 Catalog를 사용함으로써 데이터를 논리적으로 정의할 수 있어서 복잡성을 줄일 수 있다.
Trino, Hive등 쿼리 엔진을 사용하는 App에서 작업하는데 필요한 요소이다.

## Metadata layer
원본 데이터의 정보(경로,스키마,파티션 방법..)를 저장하는 파일들로 구성되어 있으며 ``Table Metadata(json)``, ``Manifest file(avro)``, ``Manifestlist file(avro)``가 저장되어 있다. 

## Data layer
``원본 데이터가 저장되어 있는 계층``이며, 쓰기 작업을 진행할 때 파일형식은 Catalog에서 지정할 수 있다. 파일형식은 Parquet, Avro, ORC를 지원한다.
Delete Data도 저장하는데 그 이유는 아래에서 설명하겠지만 Snapshot을 기반으로 동작하는 상황에서 Delete도 Snapshot을 저장하고 테이블을 읽을때 제외할 파일(Snapshot)도 같이 읽어야 하기 때문에 같이 저장한다.

## Mechanism
본격적으로 동작원리에 대해 설명하기에 앞서 쉽게 이해할 수 있도록 5단계로 구분하였다.
### 1. Catalog
![](/assets/images/posts/iceberg/mechanism-02.png)
![](/assets/images/posts/iceberg/mechanism-03.png)

Iceberg의 Catalog는 Current Metadata Pointer라는 것을 갖고 있는데, 이것은 읽을 테이블의 가장 최근의 Snapshot을 통해 쿼리 엔진이 어떤 Metadata file로 접근해야하는지 알 수 있다.

### 2. Metadata file
![](/assets/images/posts/iceberg/mechanism-04.png)
![](/assets/images/posts/iceberg/mechanism-05.png)

Metadata file은 데이터의 메타데이터가 저장되어 있는데, Current Snapshot, 즉 가장 최근의 Snapshot id를 확인할 수 있고, 해당 Snapshot을 포함하고 있는 ManifestList file의 경로를 확인할 수 있다. 

### 3. ManifestList file
![](/assets/images/posts/iceberg/mechanism-06.png)
![](/assets/images/posts/iceberg/mechanism-07.png)

쿼리 엔진이 ManifestList file에 접근하면 Snapshot id부터 시작해서 Manifest file의 경로를 확인할 수 있는데, 결정적으로 partitioning spec를 확인하여 작업하는 데 읽지 않아도 될 manifest 파일을 식별할 수 있다.
한번에 많이 읽지 않아도 되는 manifest file을 식별할 수 있기 때문에 성능상의 이점이 있고, 대용량 데이터를 작업할 때 다른 포맷에 비해 높은 성능을 발휘할 수 있다. 

### 4. Manifest file
![](/assets/images/posts/iceberg/mechanism-08.png)
![](/assets/images/posts/iceberg/mechanism-09.png)


이 파일에선 원본 파일의 경로와 형식, 각 컬럼의 통계정보를 확인할 수 있기 때문에, 쿼리의 조건절에 부합하는 Row를 식별하여 원본 파일에서 어디까지 읽을지 확인할 수 있다.

### 5. Data file
![](/assets/images/posts/iceberg/mechanism-10.png)
![](/assets/images/posts/iceberg/mechanism-11.png)

이제 모든 Scan-planning이 완료되었고, 쿼리엔진이 어떤 파일에서, 어떤 데이터까지 읽을지 계획할 수 있는 Query-plan을 세우고, 쿼리 결과를 돌려줄 수 있을 것이다.

---
# Reference
<https://www.dremio.com/blog/the-life-of-a-read-query-for-apache-iceberg-tables/#h-metadata-layer>
<https://iceberg.apache.org/docs/nightly/>
<https://tech.kakao.com/posts/656>
