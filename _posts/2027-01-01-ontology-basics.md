---
title: "[Ontology] 온톨로지와 지식그래프의 기본 개념"
date: 2027-01-01 20:26:07 +0900
categories: [onto-basics, study]
tags: [ontology, knowledge-graph, taxonomy, schema-org]
excerpt: "트리플만 있어도 지식그래프를 만들 수 있는데 온톨로지를 따로 설계하는 이유"
summary:
  - "온톨로지는 특정 분야의 개념과 속성, 관계를 정의한 지식 체계이고 개체, 범주, 속성, 관계로 구성된다."
  - "지식그래프는 온톨로지에 실제 개체와 값을 채운 구현물로 볼 수 있지만, 온톨로지가 꼭 있어야 만들 수 있는 것은 아니다."
  - "DB, 데이터 사전, 분류 체계는 각각 설명하지 못하는 의미 관계가 있고, 온톨로지는 이를 연결하는 데 쓰인다."
  - "WordNet, UMLS, Schema.org는 서로 다른 분야에서 공통 어휘를 정해 둔 사례다."
---

## 한 과제를 부르는 네 가지 이름

세미나를 진행한 연구실에는 전기차 배터리의 안전을 진단하는 AI 과제가 하나 있다. 그런데 정식 명칭이 길다 보니 안에서는 '현차 배터리 과제', '현대차 배터리 이상치 탐지 과제', '현차 전기차 배터리 과제'로 제각각 부른다고 한다. 함께 일하는 사람끼리는 다 알아듣지만, 이 이름이 적힌 문서를 AI에 맡기면 네 이름이 같은 과제인지부터 헷갈릴 수 있다.

이름과 관계를 미리 정해 두는 방법이 온톨로지(Ontology)다. 하지만 지식그래프는 온톨로지 없이도 만들 수 있고, 회사에는 이미 DB와 데이터 사전이 있는 경우가 많다. 그렇다면 온톨로지를 따로 설계해서 얻는 건 무엇일까?

## 온톨로지의 구성 요소와 지식그래프의 관계

온톨로지는 원래 존재를 연구하는 철학의 존재론에서 온 말이다. 여기서는 특정 분야의 개념과 유형이 어떤 속성을 가지고 서로 어떤 관계를 맺는지 나타낸 지식 체계를 뜻하고, 네 가지 요소로 구성된다.

- 개체(Instance): 서울대학교처럼 구체적인 대상이다.
- 범주(Class): 학생, 교수, 교육기관처럼 개체를 구분하는 이름이다.
- 속성(Property): 학생의 학번, 교육기관의 주소처럼 범주나 개체가 지닌 성질이다.
- 관계(Relation): "A는 B의 지도교수다"처럼 범주나 개체 사이를 잇는 연결이다.

세미나에서는 온톨로지를 설계도, 지식그래프를 그 설계도로 만든 구현물에 비유한다. 아래 그림의 위쪽에는 학생이 학과와 학번을 가진다는 정의만 있고, 아래쪽에는 실제 사람과 학교, 그리고 값이 들어 있다.

![위쪽 온톨로지에는 학생, 교수, 교육기관의 관계와 속성 이름이 있고, 아래쪽 지식그래프에는 실제 개체와 속성값이 있다](/assets/images/posts/ontology/s01-ontology-vs-kg.png)

범주 사이의 관계와 속성을 정의한 온톨로지(위), 같은 구조에 개체와 값을 채운 지식그래프(아래). 출처: [DSBA 세미나 1강](https://www.youtube.com/watch?v=JjtpHbRTw-U&t=410s)
{: .image-source}

다만 설계도가 꼭 있어야 하는 것은 아니다. 지식그래프의 기본 단위는 (Head, Relation, Tail)로 이루어진 트리플(Triple)이고, 트리플이 하나만 있어도 지식그래프라고 부를 수 있다. 그림 아래쪽의 속성 표가 없어도 개체 사이의 관계는 그대로 남는다.

**온톨로지가 있으면 지식그래프 전체가 같은 개념과 용어를 쓸 수 있다.** 학생에게 학번이라는 속성이 있다고 먼저 정해 두었기 때문에, 개체마다 어떤 값을 채울지도 정해진다. 배터리 과제의 네 이름도 어느 과제를 가리키는지 먼저 정해 두어야 하나의 개체로 모을 수 있다.

### 네 이름을 모은 과제 개체

과제를 개체 하나로 두고, 이름은 그 개체에 붙인다. 이름을 적을 때는 W3C의 SKOS 어휘에 있는 `prefLabel`(대표 이름)과 `altLabel`(다른 이름)을 쓸 수 있다.

```turtle
:battery_project a :Project ;
    skos:prefLabel "전기차 배터리 안전 진단 과제"@ko ;   # 정식 명칭 자리, 예시 이름
    skos:altLabel  "현차 배터리 과제"@ko ,
                   "현대차 배터리 이상치 탐지 과제"@ko ,
                   "현차 전기차 배터리 과제"@ko .
```

`:battery_project`가 과제를 가리키는 식별자이고, 이름은 그 과제를 찾는 단서가 된다. 문서에서 어떤 이름이 나오든 이름으로 개체를 찾은 다음, 담당자나 산출물 같은 나머지 사실은 이 식별자에 연결한다.

```sparql
SELECT ?project
WHERE { ?project skos:prefLabel|skos:altLabel "현차 배터리 과제"@ko . }
# 결과: :battery_project
```

다만 등록해 둔 이름만 찾을 수 있다. 누군가 '배터리 안전 과제'라는 새 이름을 쓰면 이 질의에는 아무것도 나오지 않는다. 비슷한 이름을 후보로 골라 주는 단계가 따로 필요하고, 후보가 맞는지 확인한 다음 `altLabel`에 추가해야 한다.
한 이름이 여러 과제를 가리킬 수도 있다. 배터리 과제가 하나 더 생기면 '현차 배터리 과제'만으로는 구분되지 않으니, 질의 결과가 둘 이상일 때는 기간이나 담당자를 함께 보고 고른다.

## Taxonomy, Thesaurus와 온톨로지의 차이

용어를 정리하는 체계가 온톨로지만 있는 것은 아니다. 함께 자주 나오는 Taxonomy와 Thesaurus도 지식 체계이지만, 담을 수 있는 관계가 다르다.

![Taxonomy는 동물을 상하위로 나눈 트리이고, Thesaurus는 자동차를 중심으로 동의어, 상위어, 하위어, 관련어를 연결한다](/assets/images/posts/ontology/s01-taxonomy-thesaurus.png)

상하위로만 내려가는 Taxonomy(왼쪽)와 한 단어에서 여러 관계가 뻗는 Thesaurus(오른쪽). 출처: [DSBA 세미나 1강](https://www.youtube.com/watch?v=JjtpHbRTw-U&t=448s)
{: .image-source}

Taxonomy는 동물을 척추동물과 무척추동물로 나누는 것처럼 상하위 분류를 나타내는 트리다. 반면 Thesaurus는 단어 하나를 중심에 두고 동의어, 상위어, 하위어, 관련어를 연결한다. '자동차'에서 출발하면 '차'는 동의어, '운송수단'은 상위어, '도로'는 관련어가 된다.

온톨로지는 두 체계의 성질을 모두 포함하면서 속성과 더 복잡한 관계까지 표현한다. 예를 들어 '도로'가 '자동차'의 관련어라는 데서 그치지 않고, 둘이 어떤 관계인지 이름을 붙여 정의할 수 있다.

## DB와 데이터 사전으로 설명하지 못하는 관계

회사에 DB와 데이터 사전, 분류 체계가 있으면 AI나 에이전트를 바로 붙여도 될 것 같지만, 세 가지는 각각 설명하지 못하는 부분이 있다.

![데이터베이스, 데이터 사전, 분류 체계의 핵심 역할과 연결 기준, 한계를 비교한 표](/assets/images/posts/ontology/s01-db-dictionary-taxonomy.png)

세 체계의 역할과 한계. 맨 오른쪽 열의 한계는 모두 관계를 설명하지 못하는 데서 나온다. 출처: [DSBA 세미나 1강](https://www.youtube.com/watch?v=JjtpHbRTw-U&t=816s)
{: .image-source}

DB는 키로 테이블을 조인할 수 있지만, 조인만 보고는 둘이 왜 연결되는지 알기 어렵다. 데이터 사전은 항목 하나하나의 뜻을 알려 주는 대신 항목 사이의 관계는 보여 주지 못한다. 분류 체계도 제품 분류와 공정 분류처럼 서로 다른 영역이 의미상 어떻게 이어지는지는 설명하지 못한다.

제품에 불량이 생겼을 때 이 차이가 드러난다. 같은 불량을 두고 품질팀은 검사 결과를, 생산팀은 공정 이력을, 구매팀은 자재 이력을 본다. **품목, 공정, 설비, 자재의 관계가 정의되어 있으면 불량 하나에서 출발해 세 팀의 정보를 이어서 볼 수 있다.** 어떤 공정에 문제가 생겼을 때 영향을 받는 품목을 찾는 일도 같은 관계를 따라간다.

### 불량에서 자재까지 이어지는 경로

제조 현장을 가정해 관계를 적으면 이렇다.

```turtle
:defect_17     :foundIn      :lot_0412 .        # 불량이 나온 제품 묶음
:lot_0412      :inspectedBy  :inspection_88 ;   # 품질팀
               :producedBy   :welding_0412 ;    # 생산팀
               :usesMaterial :steel_coil_31 .   # 구매팀
:welding_0412  :runOn        :welder_03 .
:steel_coil_31 :suppliedBy   :supplier_b .
```

불량 `:defect_17`에서 출발해 제품 묶음으로 가면 검사 결과, 용접 설비, 자재 공급사가 모두 이어진다.

```sparql
SELECT ?inspection ?equipment ?supplier
WHERE {
    :defect_17 :foundIn ?lot .
    ?lot :inspectedBy ?inspection ;
         :producedBy/:runOn ?equipment ;
         :usesMaterial/:suppliedBy ?supplier .
}
# 결과: :inspection_88, :welder_03, :supplier_b
```

같은 관계를 반대로 따라가면 영향 범위가 나온다. 원인이 3번 용접기였다면 `?lot :producedBy/:runOn :welder_03`으로 그 설비를 거친 제품 묶음을 모두 찾는다.

이 조회는 DB 조인으로도 할 수 있다. 차이는 `producedBy`와 `usesMaterial`이라는 관계의 뜻이 데이터와 함께 남는다는 점이다. 세 팀의 테이블에서 어느 키가 무엇을 뜻하는지 아는 사람이 조인을 짜 주지 않아도, 관계 이름을 보고 경로를 고를 수 있다.
반대로 조회 경로가 늘 같고 테이블의 뜻을 모두가 안다면 조인으로 충분하다. 세 팀이 제품 묶음을 서로 다른 번호로 기록하고 있다면 온톨로지를 만들어도 경로가 끊기므로, 번호부터 맞춰야 한다.

### 관계 정의의 담당

제품 묶음과 공정, 자재를 잇는 관계를 누가 정의할지도 따로 정해야 한다. GraphRAG를 만든다면 온톨로지 스키마를 어디까지 자동으로 추출하고 어디서부터 사람이 설계해야 하는지, 나도 아직 기준을 찾지 못했다.

## WordNet, UMLS, Schema.org의 공통 어휘

이미 널리 쓰이는 사례를 보면 온톨로지가 맞추려는 대상이 분야마다 다르다. WordNet은 프린스턴 대학교에서 만든 영어 어휘 데이터베이스로, 단어를 동의어 집합(synset)으로 묶고 집합끼리 상위어, 하위어 같은 의미 관계로 연결한다.

의료 분야의 UMLS는 배터리 과제와 비슷한 문제를 훨씬 큰 규모로 푼다. 같은 질병이나 약물도 용어 체계마다 표현이 달라서, 미국 국립의학도서관(NLM)이 여러 생의학 어휘 체계를 하나로 통합했다. 2026AB 판 통계를 보면 개념 이름을 제공한 출처가 196개, 개념은 약 355만 개다. 그 안에서 Metathesaurus는 무엇이 같은 개념인지를, Semantic Network는 그 개념이 어떤 종류이고 종류끼리 어떤 관계인지를 정리한다.
배터리 과제에 식별자를 하나 두고 이름을 붙인 것처럼, Metathesaurus도 뜻이 같은 이름을 모두 개념 식별자(CUI) 하나에 연결한다. 예를 들어 여러 출처에 있는 두통의 이름은 `C0018681`로 모인다.

Schema.org는 웹 페이지의 의미를 검색엔진과 공유하려고 만든 공통 어휘다.

![같은 식당 정보를 담은 일반 HTML 두 개는 class 이름과 구조가 다르고, Schema.org를 적용한 HTML에는 Restaurant, name, priceRange, ratingValue가 표시되어 있다](/assets/images/posts/ontology/s01-schema-org.png)

같은 식당 정보라도 일반 HTML(위)은 페이지마다 이름이 다르지만, Schema.org(아래)를 적용하면 정해진 속성 이름을 쓴다. 출처: [DSBA 세미나 1강](https://www.youtube.com/watch?v=JjtpHbRTw-U&t=1266s)
{: .image-source}

사람은 `$$$`를 보고 가격대라고 짐작한다. 하지만 프로그램은 페이지 구성이 바뀌어 `class` 이름까지 달라지면 같은 정보인지 알기 어렵다. Schema.org를 적용하면 이 내용이 `Restaurant`이고 가격대는 `priceRange`, 평점은 `ratingValue`라고 표시할 수 있어서, 화면을 새로 꾸며도 의미는 그대로 남는다.

## 마무리

배터리 과제의 네 이름을 AI가 하나로 알아보게 하려면 그래프를 그리기 전에 무엇을 같은 것으로 볼지부터 정해야 한다. 트리플은 그 합의가 없어도 쌓을 수 있지만, 그러면 같은 대상이 이름마다 다른 개체로 나뉠 수 있다. DB와 데이터 사전이 이미 있더라도 거기에 빠진 관계의 의미는 온톨로지로 채워야 한다.

그래서 온톨로지가 필요한지 판단할 때는 두 가지를 먼저 확인해 볼 만하다.

- 같은 대상을 부서나 문서마다 다른 이름으로 부르고 있는가?
- 한 사건을 따라가려면 여러 팀의 정보를 이어서 봐야 하는가?

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 1주차 S01. 오리엔테이션 및 기본 개념](https://www.youtube.com/watch?v=JjtpHbRTw-U)
- [WordNet](https://wordnet.princeton.edu/)
- [Unified Medical Language System (UMLS)](https://www.nlm.nih.gov/research/umls/index.html)
- [UMLS Metathesaurus Statistics, 2026AB](https://www.nlm.nih.gov/research/umls/knowledge_sources/metathesaurus/release/statistics.html)
- [UMLS: Unique Identifiers in the Metathesaurus](https://nlm.nih.gov/research/umls/new_users/online_learning/Meta_005.html)
- [SKOS Primer](https://www.w3.org/TR/skos-primer/)
- [Schema.org](https://schema.org/)
