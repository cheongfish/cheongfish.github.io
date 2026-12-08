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
  - "Hive는 데이터를 업데이트하거나 삭제할 때 새로 써야 했고, Iceberg는 이 한계와 메타스토어 의존성을 해결하려고 나왔다."
  - "Netflix가 내부 데이터 관리 문제 때문에 만들었다가 Apache 인큐베이터 프로젝트로 기여됐고, 점차 대규모 데이터 관리 표준으로 자리 잡았다."
---

최근에 업무 하면서 Iceberg에 대해 공부해볼 기회가 생겨, 발표했던 자료를 토대로 기록을 남기려고 한다.
이번 글에선 Iceberg가 무엇이고 어떤 배경에서 등장했는지 적었다.
Iceberg를 이해하려면 숙지해야 할 핵심 단어들이 몇 가지 있는데, 다음 글인 Keywords에 정리해 두었으니 같이 보면 이해하는 데 도움이 될 것이다.

## What is Iceberg?

![공식문서 Docs](/assets/images/posts/iceberg/overview-01.png)

![AWS ](/assets/images/posts/iceberg/overview-02.png)

위에 사진들은 Iceberg 공식문서와 AWS 공식문서에서 Iceberg의 설명을 캡쳐한 사진이다.

요약하자면 **대용량 데이터 처리를 위한 테이블 포맷**이며, Spark, Trino, Flink 등등의 컴퓨팅 엔진과 결합하여 **SQL 테이블처럼 동작하는 고성능 테이블 포맷**이다.

## What is Background?

기존에 데이터 웨어하우스를 구축하던 Hive는 Hadoop의 설계 철학(Write Once, Read Many) 때문에 데이터를 업데이트하거나 삭제할 때 새로운 데이터를 작성해야 했다.
Iceberg는 이런 Hive의 한계(데이터 업데이트 및 스키마 진화 문제)와 메타스토어 의존성을 해결하기 위해 등장하였다.

처음엔 Netflix가 내부 데이터 관리 문제를 해결하려고 개발했는데, 이후 Apache 인큐베이터 프로젝트로 기여되었고, 많은 관심을 받으며 점차 대규모 데이터 관리 표준으로 자리 잡았다.

Hive와 비교해서 무엇이 다른지는 마지막 글인 Features에서 특징별로 정리했다.

---

# Reference

- [Iceberg Docs](https://iceberg.apache.org/docs/nightly/)
- [https://developers-haven.tistory.com/50](https://developers-haven.tistory.com/50)
