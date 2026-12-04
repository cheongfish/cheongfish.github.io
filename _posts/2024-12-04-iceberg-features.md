---
title: "[Iceberg] Features"
date: 2024-12-04 18:13:25 +0900
categories: [data-engineering]
tags: [iceberg]
excerpt: "Iceberg의 특징을 간단하게 적은 글"
---

이번 글에선 왜 Iceberg가 많은 관심을 받고 현대의 Data Lakehouse를 구축할 때 많이 사용되는지 알아보려고 한다.
# Features
![](/assets/images/posts/iceberg/features-01.png)
이 사진은 공식문서의 하단에서 기본 원리를 이해하는데 중요하다고 생각하는 특징들을 강조한 것이다. 
구축해보고 테스트 단계까지만 진행했던 수준이라서 추후 실제로 도입하고 운영할 때 나머지 특징들에 대해서도 소개할 예정이다.

## Evolutions
Iceberg가 출시되기 전에는 Apache Hadoop과 연계하여 Apache Hive를 데이터 웨어하우스를 구축하는데 많이 사용하였다.
하지만 테이블의 Schema, partition spec을 유연하게 변경하지 못하는 게 한계점으로 지적되었다. 
Hive가 나왔을 땐 배치작업이 주요 흐름이었지만 시간이 지나면서 실시간 이행작업의 중요성이 높아지면서 이 단점이 더 크게 부각되었다.
Iceberg는 스냅샷을 기준으로 메타데이터와 데이터 파일을 생성하기 때문에 변경이 생기면 Metadata파일에 추가함으로써 유연하게 변경할 수 있다.
새로운 **디렉토리를 만들지 않고 파일을 변경한다는 점에서 진화(Evolution)라고 할 수 있는 것이다.**
## Hidden Partitioning
hive에서 파티션을 지정하게 되면 디렉토리가 생겨서 작업할 때 디렉토리안에 숨겨진 데이터 파일을 찾는 작업으로 인해 **테이블이 많고, 파티션 깊이가 깊어지면 성능이 떨어질 수 있다.**
![hive](/assets/images/posts/iceberg/features-02.png)
반면에 Iceberg는 Partition Spec이 Metadata의 key로 명시되어 있어 디렉토리 구조로 보이지 않고 파일 안에 포함되어 있기 때문에 Hidden Partitioning이라고 할 수 있다.
![](/assets/images/posts/iceberg/features-03.png)

## Serializable isolation
![](/assets/images/posts/iceberg/features-04.png)

**Serializable isolation**은 RDBMS에서 ACID(트랜잭션의 4요소)를 보장하기위한 가장 **엄격한 격리수준**이다. 
단어 그대로 모든 트랜잭션이 **서로 독립적으로 실행될 수 있도록 보장**하는데
이 방식으로 트랜잭션을 격리하면 데이터를 **일관적이고 안정적으로 저장**할 수 있다.
하지만 어떤 작업자가 트랜잭션을 처리하고 있으면 다른 유저는 작업을 할 수 없기 때문에 
병렬작업을 처리할 수 없고 이는 성능저하로 이어진다.
## Optimistic Concurrency
Iceberg가 격리수준을 엄격하게 가져가면서 높은 성능을 발휘할 수 있는 이유는 
**Optimistic Concurrency(낙관적 동시성 제어)** 를 채택하기 때문이다.
**항상 커밋된 스냅샷만 이용해서 데이터를 처리**하기 때문에 **한 자원에 대해 경합과정을 일으키지 않는다.**
그렇기 때문에 병렬작업을 지원함으로써 높은 성능을 발휘할 수 있다.


## OUTRO
지금까지 Iceberg가 왜 관심을 많이 받고 많이 사용되고 있는지 알아봤다.
다시 한번 정리하자면 **스키마와 파티셔닝 방식이 유연**하고 
**데이터를 일관적이고 안정적으로 저장**함에도 불구하고 **성능이 뛰어나기 때문이다.**

---
# Reference
<https://iceberg.apache.org/docs/nightly/>
<https://mangkyu.tistory.com/299>
<https://tech.kakao.com/posts/656>
