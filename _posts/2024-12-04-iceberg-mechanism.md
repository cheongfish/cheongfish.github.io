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
  - "ManifestList file에서 읽지 않아도 될 manifest file을 먼저 걸러내서, 파일이 많은 테이블일수록 확인할 파일이 크게 줄어든다."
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

Catalog는 여러 데이터 처리 엔진과의 통합을 가능하게 하는 중앙 관리 허브 역할을 한다.
Catalog를 사용하면 데이터를 논리적으로 정의할 수 있어서 복잡성을 줄일 수 있고, Trino, Hive 등 쿼리 엔진을 사용하는 App에서 작업하는 데 필요한 요소이다.

Metadata layer는 원본 데이터의 정보(경로, 스키마, 파티션 방법 등)를 저장하는 파일들로 구성되어 있으며, `Table Metadata(json)`, `Manifest file(avro)`, `Manifestlist file(avro)`가 저장되어 있다.

Data layer는 원본 데이터가 저장되어 있는 계층이며, 쓰기 작업을 진행할 때의 파일형식은 테이블 속성 `write.format.default`로 지정할 수 있다. 기본값은 Parquet이고 Avro, ORC도 지원한다.
Delete Data도 여기에 같이 저장한다.
원본 파일을 고치지 않고 삭제된 Row를 Delete file로 남기는 방식에서는 테이블을 읽을 때 이 파일도 같이 읽어서 삭제된 Row를 제외해야 하기 때문이다.
그래서 Delete file이 쌓일수록 읽기가 느려질 수 있고, 주기적으로 원본 파일과 합쳐 주어야 한다. 이 비용은 [읽기 비용과 쓰기 비용](/write-cost-vs-read-cost/) 글에서 따로 다뤘다.

## Mechanism

쉽게 이해할 수 있도록 읽기 과정을 5단계로 구분하였다.

### 1~2. Catalog와 Metadata file

![](/assets/images/posts/iceberg/mechanism-02.png)

![](/assets/images/posts/iceberg/mechanism-03.png)

Iceberg의 Catalog는 Current Metadata Pointer라는 것을 갖고 있다.
쿼리 엔진은 이것을 보고, 읽을 테이블의 가장 최근 Snapshot을 기준으로 어떤 Metadata file로 접근해야 하는지 알 수 있다.

![](/assets/images/posts/iceberg/mechanism-04.png)

![](/assets/images/posts/iceberg/mechanism-05.png)

Metadata file에는 데이터의 메타데이터가 저장되어 있다.
여기서 Current Snapshot, 즉 가장 최근의 Snapshot id를 확인할 수 있고, 해당 Snapshot이 가리키는 ManifestList file의 경로를 확인할 수 있다.

### 3. ManifestList file

![](/assets/images/posts/iceberg/mechanism-06.png)

![](/assets/images/posts/iceberg/mechanism-07.png)

쿼리 엔진이 ManifestList file에 접근하면 Snapshot id부터 시작해서 Manifest file의 경로를 확인할 수 있다.
결정적으로 여기에는 manifest file마다 파티션 값의 범위(`partitions`)도 적혀 있어서, 조건절과 비교하면 읽지 않아도 될 manifest 파일을 식별할 수 있다.
캡처한 테이블은 파티션을 나누지 않아서 `partitions`가 비어 있다. 날짜로 파티션을 나눈 테이블이라면 이런 값이 들어간다.

```text
manifest      파티션 값의 범위             12월 2일을 조회할 때
m1.avro       2026-12-01 ~ 2026-12-01    건너뜀
m2.avro       2026-12-02 ~ 2026-12-02    읽음
m3.avro       2026-12-03 ~ 2026-12-03    건너뜀
```

manifest file 하나를 건너뛰면 거기에 적힌 원본 파일을 전부 확인하지 않아도 된다.
그래서 파일이 많은 테이블일수록 이 단계에서 줄어드는 일이 크다.

### 4. Manifest file

![](/assets/images/posts/iceberg/mechanism-08.png)

![](/assets/images/posts/iceberg/mechanism-09.png)

이 파일에선 원본 파일의 경로와 형식, 각 컬럼의 통계정보를 확인할 수 있다.
통계정보에는 파일마다 컬럼의 최솟값과 최댓값 등이 들어 있어서, 쿼리의 조건절에 부합하는 Row가 없는 원본 파일은 읽지 않고 건너뛸 수 있다.

캡처에서 `key`가 3인 컬럼을 보면 `lower_bounds`와 `upper_bounds`가 모두 `cheongwoo2`이다.
이 컬럼에서 `cheongwoo1`을 찾는 쿼리라면 찾는 값이 최솟값보다 작으니, 파일을 열지 않고도 맞는 Row가 없다는 것을 알 수 있다.
반대로 `cheongwoo2`를 찾는다면 범위 안에 있으니 파일을 읽어야 한다.

### 5. Data file

![](/assets/images/posts/iceberg/mechanism-10.png)

![](/assets/images/posts/iceberg/mechanism-11.png)

이제 모든 Scan-planning이 완료되었고, 쿼리 엔진은 앞 단계에서 추려낸 Data file만 읽어서 쿼리 결과를 돌려줄 수 있을 것이다.

## 조건절에 따라 달라지는 읽기 범위

두 단계에서 실제로 얼마나 걸러지는지는 작은 테이블로도 확인할 수 있다.
날짜로 파티션을 나눈 테이블에 사흘 치 데이터를 하루씩 넣으면 manifest file이 3개 생긴다. 하루 치는 `user_id` 순서대로 1~1000, 1001~2000, 2001~3000을 담은 파일 3개로 나눴다.

```sql
CREATE TABLE lake.db.events (
    event_id   BIGINT,
    user_id    BIGINT,
    event_time TIMESTAMP
) USING iceberg
PARTITIONED BY (days(event_time))
TBLPROPERTIES ('write.distribution-mode' = 'none');
```

마지막 줄은 실험을 위한 설정이다. 기본 설정에서는 이 정도로 작은 데이터가 하루 치씩 파일 하나로 합쳐져서, 통계정보로 파일을 거르는 모습을 볼 수 없다.

Spark 3.5와 Iceberg 1.10에서 조건절을 바꿔 가며 Scan-planning 결과를 보면 이렇게 나온다.

| 조건절 | 읽은 manifest | 읽을 원본 파일 |
|---|---|---|
| 없음 | 3개 중 3개 | 9개 중 9개 |
| 12월 2일 | 3개 중 1개 | 9개 중 3개 |
| `user_id = 1500` | 3개 중 3개 | 9개 중 3개 |
| 12월 2일, `user_id = 1500` | 3개 중 1개 | 9개 중 1개 |

날짜 조건은 파티션 값의 범위와 비교되어 manifest file부터 걸러진다.
반면 `user_id`는 파티션이 아니라서 manifest file은 모두 열어야 하고, 그 안의 통계정보로 원본 파일을 걸러낸다.
두 조건을 함께 쓰면 두 단계가 모두 작동해서 파일 하나만 남는다.

### 통계정보로 거르지 못하는 데이터 배치

통계정보가 있다고 항상 파일을 건너뛸 수 있는 것은 아니다.
같은 데이터를 `user_id`가 뒤섞인 채로 저장하면 파일 3개의 범위가 1~2998, 2~3000, 4~2999로 서로 겹친다.
1500은 세 파일의 범위에 모두 들어가기 때문에 날짜 조건을 함께 줘도 그날의 파일 3개를 다 읽어야 한다.

이럴 때는 자주 조회하는 컬럼을 기준으로 정렬해서 파일을 다시 쓰면 된다.

```sql
CALL lake.system.rewrite_data_files(
    table      => 'db.events',
    strategy   => 'sort',
    sort_order => 'user_id',
    options    => map('rewrite-all', 'true')
);
```

`rewrite-all`을 뺀 기본 설정에서는 작은 파일이 여러 개 모인 경우처럼 정해진 조건에 맞는 파일만 다시 쓰기 때문에, 정렬되지 않은 파일이 그대로 남을 수 있다.
하루 300만 건을 뒤섞어 저장한 테이블에서 위의 명령을 실행하면, 모두 1~300만 근처로 겹치던 하루 치 파일 3개의 범위가 약 100만씩 겹치지 않게 나뉜다.

다만 파일을 전부 다시 쓰는 비용이 들고, 정렬 기준이 아닌 컬럼은 여전히 범위가 겹칠 수 있다.
그래서 조건절에 자주 나오는 컬럼부터 확인하고, `files` 메타데이터 테이블에서 그 컬럼의 범위가 얼마나 겹치는지 본 다음에 정하는 것이 좋다.

```sql
SELECT file_path,
       readable_metrics.user_id.lower_bound,
       readable_metrics.user_id.upper_bound
FROM lake.db.events.files;
```

## 마무리

Select 쿼리 하나를 질의해도 쿼리 엔진은 Data file을 바로 읽지 않고, Catalog에서 시작해 메타데이터부터 확인한다.
읽을 범위가 크게 줄어드는 지점은 두 곳인데, ManifestList file에서는 읽지 않아도 될 manifest file을, Manifest file에서는 조건절에 맞는 Row가 없는 원본 파일을 걸러낸다.
스키마나 파티션이 바뀌거나 조건절이 추가돼도 원리는 크게 벗어나지 않으니, 다른 상황이 궁금할 때도 어느 단계에서 무엇이 걸러지는지부터 보면 된다.
파티션과 통계정보가 있는데도 쿼리가 느리다면, 조건절에 쓴 컬럼의 값이 파일마다 뒤섞여 있지 않은지 확인해 볼 만하다.

---

# Reference

- <https://www.dremio.com/blog/the-life-of-a-read-query-for-apache-iceberg-tables/#h-metadata-layer>
- <https://iceberg.apache.org/docs/nightly/>
- <https://iceberg.apache.org/docs/latest/performance/>
- <https://iceberg.apache.org/docs/latest/configuration/>
- <https://iceberg.apache.org/docs/latest/spark-procedures/>
- <https://iceberg.apache.org/spec/>
- <https://tech.kakao.com/posts/656>
