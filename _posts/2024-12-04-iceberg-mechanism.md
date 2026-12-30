---
title: "[Iceberg] Mechanism"
date: 2024-12-04 08:45:56 +0900
categories: [data-lakehouse, concept]
tags: [iceberg]
redirect_from:
  - /data-engineering/iceberg-mechanism/
excerpt: "Iceberg에서 Select쿼리를 질의하면 어떤 원리로 동작하는지 적은 글"
summary:
  - "Iceberg는 Catalog, Metadata layer, Data layer 세 계층으로 나뉜다."
  - "쿼리 엔진은 Catalog, Metadata file, ManifestList file, Manifest file, Data file 순서로 내려가면서 읽을 범위를 좁힌다."
  - "ManifestList file에서 읽지 않아도 될 manifest file을 먼저 걸러내서, 대용량 데이터에서도 성능이 잘 나온다."
  - "Manifest file에서는 조건절에 맞는 Row가 없는 원본 파일을 걸러낸다."
---

## 전부 열어 볼 수 없는 데이터 파일

Iceberg에서 쿼리를 질의하면 쿼리 엔진은 Catalog부터 Data file까지 차례로 내려가면서 읽을 범위를 좁힌다.
Keywords 글을 보지 않았다면 이해하기 어려울 수 있으니, 먼저 보고 오는 것을 추천한다.
가장 간단한 Select 쿼리의 동작원리를 설명하였지만, 다른 조건이 추가됐을 때(스키마 변화, 파티션 변화, 조건절 추가 등등)도 원리는 크게 벗어나지 않는다.
그래서 본문 내용을 잘 이해한다면 다양한 상황에서의 동작원리도 쉽게 이해할 수 있을 것이다.

데이터 파일이 아무리 많아도 조건절에 맞는 데이터는 그중 일부에만 있을 수 있다.
그렇다고 어떤 파일이 필요 없는지 알아내려고 파일을 전부 열어 본다면 읽을 범위를 좁히는 의미가 없다.

## Layers

![](/assets/images/posts/iceberg/mechanism-01.png)

Iceberg의 계층은 Catalog, Metadata layer, Data layer로 구분되어 있다.

### Catalog

여러 데이터 처리 엔진과의 통합을 가능하게 하는 중앙 관리 허브 역할을 한다.
Catalog를 사용하면 데이터를 논리적으로 정의할 수 있어서 복잡성을 줄일 수 있고, Trino, Hive 등 쿼리 엔진을 사용하는 App에서 작업하는 데 필요한 요소이다.

### Metadata layer

원본 데이터의 정보(경로, 스키마, 파티션 방법 등)를 저장하는 파일들로 구성되어 있으며, `Table Metadata(json)`, `Manifest file(avro)`, `Manifestlist file(avro)`가 저장되어 있다.

### Data layer

원본 데이터가 저장되어 있는 계층이며, 쓰기 작업을 진행할 때의 파일형식은 Catalog에서 지정할 수 있다. 파일형식은 Parquet, Avro, ORC를 지원한다.
Delete Data도 여기에 같이 저장한다.
원본 파일을 고치지 않고 삭제된 Row를 Delete file로 남기는 방식에서는 테이블을 읽을 때 이 파일도 같이 읽어서 삭제된 Row를 제외해야 하기 때문이다.

## Mechanism

쉽게 이해할 수 있도록 읽기 과정을 5단계로 구분하였다.

### 1. Catalog

![](/assets/images/posts/iceberg/mechanism-02.png)

![](/assets/images/posts/iceberg/mechanism-03.png)

Iceberg의 Catalog는 Current Metadata Pointer라는 것을 갖고 있다.
쿼리 엔진은 이것을 보고, 읽을 테이블의 가장 최근 Snapshot을 기준으로 어떤 Metadata file로 접근해야 하는지 알 수 있다.

### 2. Metadata file

![](/assets/images/posts/iceberg/mechanism-04.png)

![](/assets/images/posts/iceberg/mechanism-05.png)

Metadata file에는 데이터의 메타데이터가 저장되어 있다.
여기서 Current Snapshot, 즉 가장 최근의 Snapshot id를 확인할 수 있고, 해당 Snapshot이 가리키는 ManifestList file의 경로를 확인할 수 있다.

### 3. ManifestList file

![](/assets/images/posts/iceberg/mechanism-06.png)

![](/assets/images/posts/iceberg/mechanism-07.png)

쿼리 엔진이 ManifestList file에 접근하면 Snapshot id부터 시작해서 Manifest file의 경로를 확인할 수 있다.
결정적으로 partitioning spec을 확인해서 작업하는 데 읽지 않아도 될 manifest 파일을 식별할 수 있다.
읽지 않아도 되는 manifest file을 한 번에 많이 걸러낼 수 있기 때문에 성능상의 이점이 있고, 대용량 데이터를 작업할 때 다른 포맷에 비해 높은 성능을 발휘할 수 있다.

### 4. Manifest file

![](/assets/images/posts/iceberg/mechanism-08.png)

![](/assets/images/posts/iceberg/mechanism-09.png)

이 파일에선 원본 파일의 경로와 형식, 각 컬럼의 통계정보를 확인할 수 있다.
통계정보에는 파일마다 컬럼의 최솟값과 최댓값 등이 들어 있어서, 쿼리의 조건절에 부합하는 Row가 없는 원본 파일은 읽지 않고 건너뛸 수 있다.

### 5. Data file

![](/assets/images/posts/iceberg/mechanism-10.png)

![](/assets/images/posts/iceberg/mechanism-11.png)

이제 모든 Scan-planning이 완료되었고, 쿼리 엔진은 앞 단계에서 추려낸 Data file만 읽어서 쿼리 결과를 돌려줄 수 있을 것이다.

## 마무리

Select 쿼리 하나를 질의해도 쿼리 엔진은 Data file을 바로 읽지 않고, Catalog에서 시작해 메타데이터부터 확인한다.
읽을 범위가 크게 줄어드는 지점은 두 곳인데, ManifestList file에서는 읽지 않아도 될 manifest file을, Manifest file에서는 조건절에 맞는 Row가 없는 원본 파일을 걸러낸다.
스키마나 파티션이 바뀌거나 조건절이 추가돼도 원리는 크게 벗어나지 않으니, 다른 상황이 궁금할 때도 어느 단계에서 무엇이 걸러지는지부터 보면 된다.

---

# Reference

- <https://www.dremio.com/blog/the-life-of-a-read-query-for-apache-iceberg-tables/#h-metadata-layer>
- <https://iceberg.apache.org/docs/nightly/>
- <https://tech.kakao.com/posts/656>
