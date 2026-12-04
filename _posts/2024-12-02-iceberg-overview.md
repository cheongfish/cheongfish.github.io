---
title: "[Iceberg] Overview"
date: 2024-12-02 17:41:42 +0900
categories: [data-engineering]
tags: [iceberg]
excerpt: "Iceberg를 공부하면서 개념 및 특성을 정리한 글"
---

# Iceberg Series Contents
* [Keywords]({% post_url 2024-12-02-iceberg-keywords %})

---


최근에 업무 하면서 Iceberg에 대해 공부해볼 기회가 생겨 발표했던 자료를 토대로 기록을 남기려고 한다.
이번 글에서 Iceberg의 등장배경과 특성에 대해 적었는데, Iceberg 를 이해하기 위해선 숙지해야 할 몇가지 핵심 단어들이 있는데, 그 단어들에 대해 적은 글을 보고 오면 이해하는 데 도움이 될 것이다.

## What is Iceberg?

![공식문서 Docs](/assets/images/posts/iceberg/overview-01.png)
![AWS ](/assets/images/posts/iceberg/overview-02.png)
위에 사진들은 Iceberg 공식문서와 AWS 공식문서에서 Iceberg의 설명을 캡쳐한 사진이다.

요약하자면 **대용량 데이터 처리를 위한 테이블 포맷**이며, Spark,Trino,Flink 등등의 **컴퓨팅 엔진과 결합하여 SQL 테이블처럼 동작하는 고성능 테이블 포맷**이다.
## What is Background?
* 기존에 데이터 웨어하우스를 구축하던 Hive는 Hadoop의 설계 철학(Write Once, Read Many) 때문에 데이터 업데이트나 삭제 작업 시 새로운 데이터를 작성해야 했다.
* Hive의 메타스토어 의존성과 함께 기존 Hive의 한계(데이터 업데이트 및 스키마 진화 문제)를 해결하기 위해 등장하였다.
* Netflix가 내부 데이터 관리 문제를 해결하기 위해 개발한 후 Apache 인큐베이터 프로젝트로 기여되었고, 이후 많은 관심을 받으며 점차 대규모 데이터 관리 표준으로 자리 잡았다.
## What is Difference?
### 직렬화 가능한 격리 수준(Serializable Isolation)
 * Iceberg는 **직렬화 가능한 격리 수준**을 제공하여 **가장 높은 수준의 데이터 일관성**을 보장한다.
 * 읽기 작업은 항상 **커밋된 스냅샷**만을 사용하며, 쓰기 작업은 파일을 추가하고
제거하는 작업을 하나의 연산으로 처리하여 직렬화된 격리 수준을 구현한다. 
* 격리수준이 높음에도 불구하고 스냅샷을 기반으로 처리하기 때문에
 병렬작업을 진행할 수 있고, 높은 성능을 발휘할 수 있다.
### 속도(Speed)
* Iceberg는 **매니페스트 리스트**를 활용하여 작업 계획 시 O(n) 호출을 사용하지 않는다.
* 스캔 대상이 아닌 파일을 건너뛰며, **작업 크기에 관계없이 효율적인 처리**가 가능하다.

### 확장성(Scale)
* 작업 계획은 주로 클라이언트에서 처리되어 중앙 메타데이터 저장소의 병목 현상이 발생하지 않는다. 
* **메타데이터**는 비용 기반 최적화 정보를 포함하며, 다양한 쿼리 엔진과 호환이 가능하다.

### 진화(Evolution)
* Schema Evolution , Partition Evolution
* 컬럼 추가, 삭제, 이름 변경, 순서 변경 등이 가능하며, 원본 데이터를 수정하지 않고, 메타데이터만 변경하여 처리할 수 있다.
* hive와 달리 같은 파일에서 변경하기 때문에 **진화(Evolution)**라고 표현함

---


# Reference
[Iceberg Docs](https://iceberg.apache.org/docs/nightly/)
[https://developers-haven.tistory.com/50](https://developers-haven.tistory.com/50)
