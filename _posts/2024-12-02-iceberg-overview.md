---
title: "[Iceberg] Overview"
date: 2024-12-02 17:41:42 +0900
categories: [data-lakehouse, concept]
tags: [iceberg]
redirect_from:
  - /data-engineering/iceberg-overview/
excerpt: "Iceberg가 무엇이고 왜 등장했는지 정리한 글"
summary:
  - "Iceberg는 대용량 데이터 처리를 위한 테이블 포맷으로, Spark, Trino, Flink 같은 컴퓨팅 엔진과 붙어서 SQL 테이블처럼 동작한다."
  - "Hive는 파티션만 메타스토어에 적고 파일은 디렉터리를 조회해서 찾는데, Iceberg는 테이블을 이루는 파일 목록을 직접 관리해서 이 한계를 풀려고 나왔다."
  - "Netflix가 내부 데이터 관리 문제 때문에 만들었다가 Apache 인큐베이터를 거쳐 2020년에 정식 프로젝트가 됐고, 점차 대규모 데이터 관리 표준으로 자리 잡았다."
---

## Hive에서 까다로웠던 데이터 수정과 삭제

최근에 업무를 하면서 Iceberg에 대해 공부해볼 기회가 생겨, 발표했던 자료를 토대로 기록을 남기려고 한다.
그 시작으로 Iceberg가 무엇이고 어떤 배경에서 등장했는지부터 적었다.
Iceberg를 이해하려면 숙지해야 할 핵심 단어들이 몇 가지 있는데, 다음 글인 Keywords에 정리해 두었으니 같이 보면 이해하는 데 도움이 될 것이다.

Iceberg가 나오기 전에 데이터 웨어하우스를 구축할 때는 Hive를 썼다.
그런데 Hive에서는 이미 저장한 데이터를 고치거나 지우는 일이 간단하지 않았고, Netflix도 내부 데이터를 관리하면서 문제를 겪고 있었다.

## Iceberg의 개념 {#what-is-iceberg}

![공식문서 Docs](/assets/images/posts/iceberg/overview-01.png)

![AWS ](/assets/images/posts/iceberg/overview-02.png)

Iceberg 공식문서와 AWS 공식문서의 설명을 캡처한 사진이다.

요약하자면 Spark, Trino, Flink 등의 컴퓨팅 엔진과 결합하여 SQL 테이블처럼 동작하는, 대용량 데이터 처리를 위한 고성능 테이블 포맷이다.

## Background

기존에 데이터 웨어하우스를 구축할 때 쓰던 Hive는 Hadoop의 설계 철학(Write Once, Read Many) 때문에 데이터를 업데이트하거나 삭제할 때 새로운 데이터를 작성해야 했다.
Hive도 0.14부터는 ACID 테이블에서 `UPDATE`와 `DELETE`를 지원하지만, 처음에는 ORC 형식이면서 버킷을 나눈 테이블에서만 쓸 수 있었다.

### 디렉터리로 파일을 찾는 Hive 테이블

더 근본적인 차이는 테이블에 어떤 파일이 속하는지를 정하는 방법에 있다.
Hive는 파티션의 위치까지만 메타스토어에 적어 두고, 그 안에 어떤 파일이 있는지는 디렉터리를 조회해서 알아낸다.

```text
메타스토어:  logs 테이블, dt=2024-12-01 파티션 → /warehouse/logs/dt=2024-12-01/
파일시스템:  /warehouse/logs/dt=2024-12-01/part-0.orc
            /warehouse/logs/dt=2024-12-01/part-1.orc   ← 디렉터리를 조회해야 알 수 있음
```

Iceberg 공식문서는 이 구조에서 생기는 문제를 두 가지로 설명한다.

* 파일 여러 개를 바꾸는 작업을 한 번에 반영할 수 없다. 작업 도중에 디렉터리를 읽으면 일부만 바뀐 상태를 볼 수 있다.
* 쿼리를 계획할 때 파티션 수만큼 디렉터리를 조회해야 한다. 시간 단위로 파티션을 나눈 1년 치 테이블을 전부 읽는다면 24 × 365 = 8,760번이다.

### 파일 목록을 직접 관리하는 Iceberg 테이블

Iceberg는 테이블을 이루는 파일 목록을 메타데이터 파일에 직접 적는다.
데이터를 바꿀 때는 새 목록을 담은 메타데이터 파일을 만들어 두고, 마지막에 테이블이 가리키는 메타데이터 파일의 경로만 한 번에 바꾼다.
그래서 읽는 쪽은 바뀌기 전이나 바뀐 후의 상태만 보고, 디렉터리를 조회하지 않고도 읽을 파일을 찾는다.

다만 지금 어떤 메타데이터 파일을 봐야 하는지는 어딘가에 적어 두어야 하고, 이 역할을 Catalog가 맡는다.
Hive 메타스토어를 Iceberg의 Catalog로 쓰는 것도 가능하다. 그래서 메타스토어가 필요 없어졌다기보다, 파티션 목록을 관리하던 역할이 메타데이터 파일의 위치를 알려 주는 역할로 줄었다고 보는 편이 맞다.

관리할 것이 없어지는 것도 아니다.
데이터를 바꿀 때마다 메타데이터와 이전 데이터 파일이 남기 때문에, 오래된 Snapshot을 지우고 작은 파일을 합치는 작업을 주기적으로 해야 한다.

### Netflix에서 시작한 Apache 프로젝트

처음엔 Netflix가 내부 데이터 관리 문제를 해결하려고 개발했다.
Apache에 낸 제안서에는 Netflix의 모니터링 데이터 한 달 치(파일 270만 개)로 비교한 결과가 나온다. Hive 테이블에서 9.6분 걸리던 쿼리 계획이, 파티션과 컬럼의 최솟값, 최댓값으로 파일을 걸러낸 Iceberg에서는 25초로 줄었다.
데이터를 읽기도 전에, 어떤 파일을 읽을지 정하는 데만 그만큼 걸렸다.

이후 2018년 11월에 Apache 인큐베이터 프로젝트가 되었고, 2020년 5월에 인큐베이터를 졸업해 정식 프로젝트가 되었다.
많은 관심을 받으며 점차 대규모 데이터 관리 표준으로 자리 잡았다.

## 마무리

Hive에서 데이터를 고치고 지우기가 까다로웠던 데에는, 어떤 파일이 테이블에 속하는지를 디렉터리로 판단하는 구조도 영향을 주었다.
Iceberg는 파일 목록을 메타데이터로 직접 관리해서, Spark, Trino, Flink 같은 여러 컴퓨팅 엔진이 같은 상태를 보고 SQL 테이블처럼 쓸 수 있게 만든 테이블 포맷이다.
대신 그 메타데이터와 오래된 파일을 정리하는 일은 운영하는 쪽에 남는다.
Hive와 비교해서 무엇이 다른지는 마지막 글인 Features에서 특징별로 정리했다.

---

# Reference

- [Iceberg Docs](https://iceberg.apache.org/docs/nightly/)
- [Iceberg Docs: Reliability](https://iceberg.apache.org/docs/latest/reliability/)
- [Iceberg Docs: Maintenance](https://iceberg.apache.org/docs/latest/maintenance/)
- [Apache Incubator: Iceberg Proposal](https://cwiki.apache.org/confluence/display/INCUBATOR/IcebergProposal)
- [Apache Incubator: Iceberg Project Status](https://incubator.apache.org/projects/iceberg.html)
- [Apache Hive: Hive Transactions](https://cwiki.apache.org/confluence/display/Hive/Hive+Transactions)
- [https://developers-haven.tistory.com/50](https://developers-haven.tistory.com/50)
