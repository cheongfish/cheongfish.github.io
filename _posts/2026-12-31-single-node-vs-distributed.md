---
title: "[Data] 지역별 매출 집계로 알아보는 단일 노드와 분산 처리의 경계"
date: 2026-12-31 21:30:00 +0900
categories: [data-pipeline, concept]
tags: [data-engineering, distributed-processing, shuffle, spark, duckdb]
excerpt: "주문 집계를 여러 대로 나눌 때 생기는 비용과, 공개 벤치마크로 본 한 대의 한계를 정리한 글"
summary:
  - "단일 노드 엔진도 CPU 코어 여러 개로 일을 나누지만, 분산 엔진은 여기에 노드 사이의 통신과 조율을 더한다."
  - "그룹이 많은 집계와 큰 조인은 셔플할 데이터가 많아서 나누는 비용이 커진다."
  - "공개 벤치마크에서 DuckDB 한 대는 100GB까지 Spark보다 빨랐고, 1TB에서는 차이가 거의 없었다."
  - "읽는 양을 줄이고 한 대를 키워 본 뒤에도 시간이나 용량이 모자랄 때 여러 대로 나눈다."
---

## 코어 128개보다 빨랐던 스레드 하나

지역별 매출 집계가 느려지면 서버를 여러 대로 늘리자는 이야기가 나온다.
한 대가 한 시간 걸리는 일을 열 대로 나누면 6분에 끝날 것 같기 때문이다.

그런데 2015년에 나온 논문 [Scalability! But at what COST?](https://www.usenix.org/system/files/conference/hotos15/hotos15-paper-mcsherry.pdf)에는 이 기대와 다른 표가 실려 있다.
간선 약 14억 개짜리 트위터 그래프로 PageRank를 20번 반복하는 데 코어 128개를 쓴 Spark는 857초가 걸렸고, 노트북에서 스레드 하나로 돌린 프로그램은 300초가 걸렸다.

장비를 훨씬 많이 쓰고도 더 느렸다면, 여러 대로 나누는 데에도 비용이 들었을 것이다.
주문이 쌓여 언젠가 한 대를 벗어나야 할 때도, 그 시점을 데이터 크기만 보고 정해도 되는지는 따로 따져 봐야 한다.

## 단일 노드와 분산 처리의 실행 구조

지역별 매출은 나누기 쉬운 계산이다.
주문을 두 묶음으로 나눠 각각 지역별 합계를 구한 다음, 그 부분 합계를 한곳에서 더하면 된다.

```mermaid
flowchart TB
    O["주문 전체"] --> A["묶음 1<br/>부분 합계"]
    O --> B["묶음 2<br/>부분 합계"]
    A --> S["지역별로 합침"]
    B --> S
    S --> R["지역별 매출"]
```

한 대 안에서도 이렇게 일을 나눈다.
[PostgreSQL](https://www.postgresql.org/docs/current/parallel-plans.html)은 병렬 집계를 할 때 여러 프로세스가 테이블을 나눠 읽어 부분 결과를 만들고, 리더 프로세스가 이를 모아 최종 결과를 낸다.
[DuckDB](https://duckdb.org/why_duckdb)는 별도 서버 없이 애플리케이션 안에서 실행되고, 값을 한 행씩 처리하는 대신 큰 묶음으로 처리해서 분석 쿼리의 CPU 부담을 줄인다.

Spark는 같은 일을 여러 대에 나눈다.
[드라이버](https://spark.apache.org/docs/latest/cluster-overview.html)가 클러스터 매니저에서 자원을 받아 각 노드에 실행 프로세스를 띄우고, 작업을 잘게 나눠 보낸다.
덕분에 한 대의 CPU, 메모리, 디스크에 묶이지 않지만, 프로세스를 띄우고 작업을 나눠 주고 결과를 모으는 일이 새로 생긴다.
**한 대에서도 병렬 처리는 하고 있으므로, 분산 처리의 속도는 한 대를 제대로 썼을 때와 비교해야 한다.**

## 셔플과 작업 조율의 비용

나누는 비용은 쿼리에 따라 크게 다르다.
지역이 17곳이라면 노드마다 부분 합계가 많아야 17줄이라서, 노드 사이에 주고받을 데이터가 거의 없다.

고객별 매출은 사정이 다르다.
고객이 천만 명이고 한 고객의 주문이 여러 노드에 흩어져 있으면, 같은 고객의 데이터를 한 노드로 모아야 합계를 낼 수 있다.
이렇게 데이터를 기준에 맞춰 다시 나누는 과정이 셔플(Shuffle)이다.
[Spark 문서](https://spark.apache.org/docs/latest/rdd-programming-guide.html)는 셔플이 디스크와 네트워크를 쓰고 데이터를 직렬화해야 해서 비싼 작업이라고 설명한다.
주문과 고객처럼 큰 테이블끼리 조인할 때도 셔플이 필요할 수 있다.

도입부의 논문은 이 비용을 COST라는 기준으로 바꿔 본다.
어떤 시스템이 잘 만든 단일 스레드 프로그램을 앞지르려면 코어가 몇 개 필요한지를 묻는 값이다.
저자들이 공개된 측정치로 계산해 보니 PageRank에서 Naiad는 16개, GraphLab은 512개가 필요했고, GraphX는 공개된 구성 안에서 끝내 앞지르지 못했다.

이 숫자를 지금의 Spark에 그대로 옮길 수는 없다.
2014년 무렵의 시스템으로 그래프를 계산한 결과이고, 저자들도 비교가 완벽하거나 늘 공정하지는 않다고 밝힌다.
같은 표에서 GraphLab은 코어 128개로 249초를 기록해 단일 스레드의 300초보다 빨랐다.
그래도 코어를 128배 쓰고 얻은 차이가 그 정도라면, 서버를 늘렸을 때 빨라지는지만 보지 말고 한 대보다 얼마나 빨라졌는지도 봐야 한다.

## 공개 벤치마크로 본 한 대의 한계

그래프 계산보다 주문 집계에 가까운 비교도 있다.
Coiled가 2024년에 공개한 [TPC-H 기반 벤치마크](https://docs.coiled.io/blog/tpch)는 주문과 고객 테이블이 있는 분석 쿼리를 크기별로 돌렸다.
클라우드에서는 vCPU와 메모리의 합계를 맞춰 두고, DuckDB는 큰 서버 한 대에서, Spark는 작은 서버 여러 대에서 실행했다.
아래 표는 게시물에 공개된 쿼리별 시간을 더한 값이다.

| 데이터 크기와 장비 | DuckDB, 한 대 | Spark |
|---|---|---|
| 10GB, 노트북 코어 8개 | 25초 | 181초 |
| 100GB, 노트북 코어 8개 | 501초 | 1,434초 |
| 100GB, 클라우드 vCPU 32개 | 221초 | 624초 |
| 1TB, 클라우드 vCPU 128개 | 1,403초 | 1,525초 |
| 10TB, 클라우드 vCPU 128개 | 22개 중 14개 완료 | 완료한 쿼리 없음 |
| 10TB, 클라우드 vCPU 1,280개 | 실행 불가 | 22개 중 14개 완료 |

1TB는 DuckDB가 실패한 쿼리 하나를 빼고, 둘 다 끝낸 21개만 더했다.

10GB에서 일곱 배였던 차이는 1TB에서 거의 사라졌다.
Coiled는 클라우드에서 S3에서 데이터를 가져오는 시간이 병목이 되어 엔진의 속도 차이가 줄었다고 설명한다.
10TB가 되자 한 대로는 끝내지 못하는 쿼리가 늘었다.
하지만 vCPU 합계가 같은 Spark 클러스터는 하나도 끝내지 못했고, 장비를 10배로 늘린 뒤에야 14개를 마쳤다.

그러니 10TB 결과를 "여러 대로 나누면 된다"로 읽기는 어렵다.
나누더라도 데이터에 맞는 메모리와 설정이 함께 있어야 하고, 엔진에 따라서도 다르다.
같은 1,280개 구성에서 Dask는 21개를 끝냈는데, Coiled는 Dask를 만드는 회사이고 스스로도 Dask를 더 잘 다룬다고 밝혔다.
게다가 2024년 버전으로 잰 값이라 지금 버전에서는 결과가 다를 수 있다.

### 실제로 읽는 데이터의 크기

그렇다면 10TB를 읽는 쿼리는 얼마나 흔할까.
MotherDuck은 Amazon이 공개한 Redshift 사용 기록을 [분석](https://motherduck.com/blog/redshift-files-hunt-for-big-data/)했는데, 쿼리의 75%가 1GB 미만을 읽었고 10TB 넘게 읽은 쿼리는 0.03%였다.
다만 실행 시간으로 따지면 이 0.03%가 약 5.6%를 차지한다.

이 기록은 Redshift 전체를 대표하도록 뽑은 표본이 아니고, MotherDuck은 DuckDB 기반 서비스를 파는 회사다.
비율을 그대로 믿기보다, 우리 쿼리가 실제로 읽는 양을 먼저 재 볼 이유로 삼는 편이 맞다.
주문을 10TB 쌓아 두었어도 매일 보는 매출이 어제 하루치만 읽는다면, 한 대로 충분할 수 있다.
**따라서 저장한 전체 크기보다 쿼리 하나가 읽고 셔플하는 크기가 더 중요하다.**

### PC 한 대에서 확인한 경향

같은 경향이 작은 장비에서도 보이는지 PC 한 대에서 주문 100만 건, 1,000만 건, 1억 건으로 집계를 돌려 봤다.
엔진마다 CPU 4개와 메모리 4GiB만 주었을 때 DuckDB는 세 크기에서 모두 가장 빨랐다.
Spark는 1,000만 건까지 PostgreSQL보다 느렸지만, 1억 건에서는 지역별 합계와 고객별 합계의 쿼리 시간이 더 짧았다.
다만 Spark도 한 대에서 돌렸으므로 노드 사이의 통신 비용은 들어 있지 않고, PostgreSQL은 자체 테이블을, 나머지는 Parquet 파일을 읽었다는 차이도 있다.

## 여러 대로 나누기 전의 확인 순서

조회가 느려졌다면 먼저 읽는 양을 줄여 본다.
필요한 날짜와 컬럼만 읽게 바꾸는 것만으로 한 대에서 끝날 수도 있다.
그래도 느리면 서버 한 대의 사양을 올린다.
메모리보다 큰 데이터라고 바로 나눌 필요는 없는데, [DuckDB](https://duckdb.org/docs/lts/guides/performance/how_to_tune_workloads)처럼 중간 결과를 디스크로 넘기면서 처리하는 엔진도 있기 때문이다.

그래도 모자라면 무엇이 모자란지에 따라 나눌 이유가 달라진다.

| 부족한 자원이나 요구 | 먼저 해 볼 방법 | 분산 처리로 넘어갈 신호 |
|---|---|---|
| 메모리 | 디스크로 넘기기, 메모리 증설 | 디스크로 넘기느라 마감 시간을 넘김 |
| 처리 시간 | 읽는 범위 축소, 코어 증설 | 가장 큰 서버로도 마감 시간을 넘김 |
| 저장 용량 | 오브젝트 스토리지로 분리 | 쿼리 하나가 읽는 양이 한 대의 한계를 넘음 |
| 여러 팀의 동시 작업 | 실행 시간 분산, 서버 분리 | 공용 자원을 나누고 제한할 필요가 생김 |

여러 팀이 자원을 나눠 쓰는 문제는 데이터가 크지 않아도 생긴다.
여러 작업이 한 클러스터를 같이 쓰면 누가 먼저, 얼마나 쓸지 정해야 하고, YARN이나 YuniKorn 같은 스케줄러가 이 일을 맡는다.
한 작업이 자원을 독차지하는 것을 막을 수 있지만, 작업이 대기열에서 기다리는 시간과 스케줄러를 운영하는 일도 함께 들어온다.

### 처음부터 나누는 편이 나은 경우

한 대로 시작하라는 원칙이 늘 맞지는 않다.
서버 한 대가 멈췄을 때 처리도 함께 멈추면 안 되는 서비스는, 데이터가 작아도 여러 대가 필요하다.
이미 Spark 클러스터를 운영하는 팀이라면 작은 작업 하나를 위해 엔진을 새로 들이는 비용이 더 클 수도 있다.

## 마무리

스레드 하나가 코어 128개를 앞설 수 있었던 데에는 여러 대로 나눌 때 더해지는 통신과 조율의 비용이 있다.
데이터가 커져서 나누는 이득이 이 비용을 넘으면 분산 처리가 필요하고, 공개 벤치마크에서는 1TB를 지나면서 한 대의 한계가 드러났다.
하지만 그 경계는 장비와 쿼리에 따라 움직이므로, 남의 숫자는 어디부터 재 볼지 정하는 데 쓰는 편이 좋다.

서버를 늘리기 전에 아래 질문에 답해 보면 된다.

- 가장 느린 쿼리는 실제로 몇 GB를 읽고, 그중 얼마를 셔플하는가?
- 지금 서버의 CPU, 메모리, 디스크 가운데 무엇이 먼저 막히는가?
- 한 대를 최대로 키웠을 때도 마감 시간을 넘기는가?

---

# Reference

- [hyunsooIT(이현수), 『Apache로 읽는 데이터 기술의 지도』, 2026](https://www.linkedin.com/posts/hyunsoo-ryan-lee_%EC%B2%98%EC%9D%8C%EC%9C%BC%EB%A1%9C-%EC%95%BD-10%EB%A7%8C-%EC%9E%90-%EB%B6%84%EB%9F%89%EC%9D%98-%EC%A0%84%EC%9E%90%EC%B1%85%EC%9D%84-%EB%A7%8C%EB%93%A4%EC%97%88%EC%8A%B5%EB%8B%88%EB%8B%A4-%EA%B8%80%EB%BF%90%EB%A7%8C-%EC%95%84%EB%8B%88%EB%9D%BC-activity-7496487983059980288-cPln)
- [McSherry, Isard, Murray: Scalability! But at what COST?](https://www.usenix.org/system/files/conference/hotos15/hotos15-paper-mcsherry.pdf)
- [Coiled: DataFrames at Scale Comparison: TPC-H](https://docs.coiled.io/blog/tpch)
- [MotherDuck: Redshift Files: The Hunt for Big Data](https://motherduck.com/blog/redshift-files-hunt-for-big-data/)
- [PostgreSQL: Parallel Plans](https://www.postgresql.org/docs/current/parallel-plans.html)
- [DuckDB: Why DuckDB](https://duckdb.org/why_duckdb)
- [DuckDB: Tuning Workloads](https://duckdb.org/docs/lts/guides/performance/how_to_tune_workloads)
- [Apache Spark: Cluster Mode Overview](https://spark.apache.org/docs/latest/cluster-overview.html)
- [Apache Spark: RDD Programming Guide](https://spark.apache.org/docs/latest/rdd-programming-guide.html)
