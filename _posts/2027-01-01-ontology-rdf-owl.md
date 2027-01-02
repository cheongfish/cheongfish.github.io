---
title: "[Ontology] RDF, RDFS, OWL의 표현력 차이"
date: 2027-01-01 20:28:07 +0900
categories: [onto-basics, study]
tags: [ontology, rdf, rdfs, owl, reasoning]
excerpt: "규칙을 선언해 두어도 잘못된 데이터가 그대로 들어오는 이유"
summary:
  - "RDF는 사실을 트리플로 적고, RDFS는 범주의 계층과 관계 양쪽의 범주를 더한다."
  - "OWL은 조건, 유일성, 존재, 배타성을 규칙으로 적고, 추론기가 조건에 맞는 개체를 분류한다."
  - "빠지거나 잘못 들어간 값을 다루는 방식은 OWL과 DB, SHACL이 서로 다르다."
---

## 저자 자리에 들어간 키워드

논문과 연구자, 키워드를 정리한 연구실 온톨로지(Ontology)가 있다고 하자. 논문과 저자를 잇는 관계는 `written_by`이고, 목적어 자리에는 연구자가 온다고 선언해 두었다. 그런데 누군가 실수로 저자 자리에 사람 대신 `ontology`라는 키워드를 넣었다.

DB에서 외래 키를 잘못 넣었을 때처럼 오류가 날 것 같지만, 추론을 돌려도 경고 하나 나오지 않는다. 오히려 `ontology`가 연구자라는 사실이 하나 더 생긴다. 참여자가 한 명은 있어야 한다고 정해 둔 프로젝트에서 참여자를 비워 놓아도 조용하기는 마찬가지다.

## RDF 트리플의 표현 범위

RDF(Resource Description Framework)는 지식을 (주어, 서술어, 목적어)로 이루어진 트리플(Triple)로 쪼개서 적는 데이터 모델이다. 논문과 연구자에 관한 정보도 이렇게 한 줄씩 나뉜다.

- `(paper_001, written_by, alice)`
- `(paper_001, title, "Knowledge Graph Survey")`
- `(bob, rdf:type, PhDStudent)`

마지막 트리플의 `rdf:type`은 개체(Instance)가 어떤 범주(Class)에 속하는지 적는 서술어다. 그래서 RDF만으로도 bob이 박사과정 학생이라는 사실까지는 남길 수 있다. 하지만 박사과정 학생이 연구자의 한 종류라는 점이나 `written_by`의 주어가 논문이라는 점은 적을 어휘가 없다. 사람은 이름을 보고 짐작하지만, 기계에는 `written_by`도 그저 두 대상을 잇는 이름이다. 연구자 목록을 요청했을 때 bob이 빠져도 이상하지 않다.

## RDFS의 범주 계층과 domain/range 추론

RDFS(RDF Schema)는 이런 내용을 적을 어휘를 RDF 위에 더한다. `PhDStudent rdfs:subClassOf Researcher`라고 적으면 박사과정 학생은 모두 연구자가 되므로, bob을 연구자로 따로 등록하지 않아도 연구자에 포함된다.

![위쪽에는 Thing 아래로 Paper, Researcher, Keyword와 하위 범주가 있고, 아래쪽에는 paper_001, alice, bob, ontology 개체가 점선으로 범주에 연결되어 있다](/assets/images/posts/ontology/s09-lab-ontology.jpg)

위쪽 사각형은 범주, 아래쪽 원은 개체다. bob에서 나온 점선은 PhDStudent까지만 이어지지만, 그 위의 실선을 따라가면 Researcher에도 속한다. 출처: [DSBA 세미나 9강](https://www.youtube.com/watch?v=Ec0qHh9pyYo&t=988s)
{: .image-source}

관계에도 범주를 붙인다. `domain`은 주어 쪽, `range`는 목적어 쪽이 어느 범주에 속하는지 정한다.

```turtle
:written_by rdfs:domain :Paper ;
            rdfs:range  :Researcher .
:paper_001  :written_by :alice .

# 위의 선언과 사실에서 추론되는 내용
:paper_001  rdf:type :Paper .
:alice      rdf:type :Researcher .
```

`domain`과 `range`는 그 자리에 허용하는 범주로 읽기 쉽다. 하지만 W3C 명세의 정의는 방향이 반대여서, `written_by`의 목적어로 쓰인 대상은 `Researcher`의 개체라고 본다. 트리플을 먼저 사실로 받아들인 다음 거기서 범주를 알아내는 셈이다.

**그래서 저자 자리에 키워드를 넣으면 거절당하는 대신 연구자로 추론된다.** `ontology`는 키워드이면서 연구자인 개체가 되는데, RDFS에는 두 범주가 겹칠 수 없다고 적을 어휘가 없으니 이 상태를 모순이라고 할 근거도 없다.

## OWL의 조건, 유일성, 존재, 배타성 규칙

OWL(Web Ontology Language)은 여기에 논리 규칙을 더한다. 어떤 조건을 만족하면 이 범주에 속하는지, 값이 몇 개까지 있을 수 있는지, 두 범주가 겹쳐도 되는지를 적을 수 있다.

### EquivalentClass를 이용한 자동 분류

`subClassOf`로는 범주에 속한 개체가 어떤 성질을 지니는지 말할 수 있지만, 그 성질을 지닌 개체가 범주에 속한다고 말할 수는 없다. `EquivalentClass`는 범주와 조건이 같다고 선언하기 때문에 양쪽 방향으로 모두 추론된다. 세미나에서는 Python 라이브러리 `owlready2`로 다음 범주를 정의한다.

```python
class RecentPaper(Paper):
    equivalent_to = [Paper & pub_year.some(int)]
```

논문이면서 발행 연도가 있으면 `RecentPaper`라는 정의다. 정의만으로 분류가 바뀌지는 않고, 규칙을 읽어 새로운 사실을 이끌어 내는 추론기(reasoner)를 실행해야 결과가 반영된다.

![추론기를 실행하기 전에는 p1이 JournalPaper, p2가 ConferencePaper에만 속하고, 실행한 뒤에는 둘 다 RecentPaper가 추가된다](/assets/images/posts/ontology/s09-equivalent-class.jpg)

`sync_reasoner()` 앞뒤의 `is_a`를 비교하면, 직접 적은 적이 없는 RecentPaper가 두 논문에 추가되어 있다. 출처: [DSBA 세미나 9강](https://www.youtube.com/watch?v=Ec0qHh9pyYo&t=614s)
{: .image-source}

다만 추론기는 범주의 이름을 이해하지 못하고 적힌 조건만 따른다. 이 정의에는 연도가 있다는 조건만 있어서 1950년 논문도 `RecentPaper`가 된다. 정말 최근 논문만 모으려면 연도의 범위까지 조건에 넣어야 한다.

### 유일성, 존재, 배타성의 추론 결과

`FunctionalProperty`는 한 개체가 그 속성(Property)에 값을 최대 하나만 가진다는 규칙이다. 논문 제목에 적용하고 서로 다른 제목 두 개를 넣으면 모순이 된다. 그런데 값이 문자열이 아니라 개체라면 결과가 달라진다. 지도교수를 한 명으로 정해 두고 bob의 지도교수로 alice와 carol을 모두 적으면, 추론기는 우선 alice와 carol이 같은 사람이라고 본다. OWL은 이름이 다르다고 해서 다른 개체라고 가정하지 않기 때문이다. 둘이 다른 사람이라고 따로 적어 두었을 때만 모순이 된다.

존재는 `some`으로, 연결되는 대상의 범위는 `only`로 적는다. 프로젝트에 `has_participant.some(Researcher)`를 붙이면 참여자 가운데 연구자가 적어도 한 명 있다는 뜻이고, `only`로 바꾸면 참여자는 모두 연구자라는 뜻이다. `only`만으로는 참여자가 있다는 보장이 없어서 둘을 함께 쓰기도 한다.

배타성을 적는 `disjointWith`는 두 범주에 동시에 속하는 개체가 없다고 선언한다. `owlready2`에서는 `AllDisjoint`로 쓴다.

![JournalPaper와 ConferencePaper를 AllDisjoint로 선언한 뒤 p1을 두 범주에 모두 넣고 추론기를 실행하면 Inconsistent ontology 에러가 난다](/assets/images/posts/ontology/s09-disjoint.jpg)

JournalPaper인 p1을 ConferencePaper에도 넣으면 추론기가 모순으로 판정한다. 출처: [DSBA 세미나 9강](https://www.youtube.com/watch?v=Ec0qHh9pyYo&t=722s)
{: .image-source}

저자 자리에 들어간 키워드도 이 규칙이 있어야 드러난다. `Researcher`와 `Keyword`가 겹칠 수 없다고 선언하면, 연구자로 추론된 `ontology`가 키워드이기도 하다는 사실과 부딪친다.

```python
# written_by의 range는 Researcher다
paper_001.written_by = [kw_ontology]   # 저자 자리에 키워드를 넣는 실수
sync_reasoner()
print(kw_ontology.is_a)                # [Keyword, Researcher], 오류 없음

with onto:
    AllDisjoint([Researcher, Keyword])
sync_reasoner()                        # OwlReadyInconsistentOntologyError
```

같은 데이터인데 선언 한 줄을 더하자 조용하던 추론이 오류로 바뀐다. 다만 여기서 쓴 추론기 HermiT의 오류는 온톨로지 어딘가에 모순이 있다는 것만 알려 주고, 어느 트리플이 잘못됐는지는 짚어 주지 않는다. 모순이 하나라도 있으면 다른 추론 결과도 쓸 수 없으니, 데이터를 한꺼번에 넣지 말고 나눠 넣으면서 추론기를 돌려야 원인을 좁히기 쉽다.

**OWL에서 잘못된 데이터가 드러나려면 규칙과 사실을 합쳤을 때 논리적으로 모순이 생겨야 한다.**

## 열린 세계 가정과 입력 검증의 차이

참여자를 비워 둔 프로젝트는 `some` 규칙이 있어도 모순이 아니다. OWL은 적혀 있지 않은 사실을 거짓으로 단정하지 않고 아직 모르는 것으로 남겨 두기 때문이다. 이를 열린 세계 가정(Open-World Assumption)이라고 한다. 추론기는 참여자가 없다고 판단하는 대신, 누구인지는 모르지만 연구자가 한 명은 있다고 추론한다.

DB는 보통 반대로 동작한다. 테이블에 없는 사실은 거짓으로 보고, 필수 컬럼이 비어 있으면 저장을 막는다. 반면 OWL 2 안내서는 특정 정보가 문서에 꼭 적혀 있도록 강제할 방법이 없다고 설명한다. 여러 곳에서 모은 불완전한 지식을 합칠 때는 빈칸을 오류로 보지 않는 편이 맞지만, 등록 화면에서 필수 항목을 확인하는 용도로는 쓰기 어렵다.

값이 빠졌는지, 형식이 맞는지 검사하려면 검증 규칙을 따로 둔다. W3C의 SHACL(Shapes Constraint Language)은 RDF 그래프가 정해진 조건을 만족하는지 검증하는 언어다. 같은 "참여자는 한 명 이상"이라는 문장도 **OWL에 적으면 모르는 참여자가 있다는 추론이 되고, SHACL에 적으면 참여자가 빠졌다는 검증 결과가 된다.**

### SHACL의 검증 규칙과 결과

도입부의 두 실수를 SHACL 규칙으로 적으면 이렇다. 프로젝트에는 연구자인 참여자가 한 명 이상 있어야 하고, 논문의 저자는 연구자여야 한다.

```turtle
:ProjectShape a sh:NodeShape ;
    sh:targetClass :Project ;
    sh:property [
        sh:path     :has_participant ;
        sh:minCount 1 ;
        sh:class    :Researcher ;
    ] .

:PaperShape a sh:NodeShape ;
    sh:targetClass :Paper ;
    sh:property [
        sh:path  :written_by ;
        sh:class :Researcher ;
    ] .
```

참여자가 없는 프로젝트와, 저자 자리에 키워드가 들어간 논문을 넣고 Python 도구 pySHACL로 검사하면 위반이 두 건 나온다. 결과에서 필요한 부분만 옮겼다.

```turtle
[] a sh:ValidationReport ;
    sh:conforms false ;
    sh:result
        [ sh:focusNode     :battery_project ;
          sh:resultPath    :has_participant ;
          sh:sourceConstraintComponent sh:MinCountConstraintComponent ] ,
        [ sh:focusNode     :paper_001 ;
          sh:resultPath    :written_by ;
          sh:value         :ontology ;
          sh:sourceConstraintComponent sh:ClassConstraintComponent ] .
```

`sh:focusNode`는 문제가 있는 개체, `sh:resultPath`는 어긴 관계, `sh:value`는 잘못 들어간 값이다. 앞에서 본 모순 오류와 달리 어디를 고쳐야 하는지가 바로 나온다. 다만 SHACL은 위반을 보고할 뿐이라, 위반이 있을 때 저장을 멈추는 처리는 데이터를 넣는 프로그램에서 따로 만들어야 한다.

### 추론과 검증의 실행 순서

추론과 SHACL 검증을 함께 쓸 때는 순서가 결과를 바꾼다. 같은 데이터에 RDFS 추론을 먼저 적용하고 검사하면 위반이 한 건으로 줄어든다. `range` 선언 때문에 `ontology`가 연구자로 추론되어 저자 검사를 통과해 버리기 때문이다. 그래서 들어온 데이터는 추론하기 전에 먼저 검증해야 한다.

반대로 검증에 필요한 계층 정보를 빠뜨려도 문제가 생긴다. bob이 쓴 논문을 넣는다고 해 보자. bob은 `PhDStudent`로만 적혀 있어서, `PhDStudent rdfs:subClassOf Researcher`가 검사 대상 그래프에 없으면 SHACL은 bob을 연구자로 보지 않아 멀쩡한 논문까지 위반으로 잡는다. 입력 데이터만 넘기지 말고 온톨로지의 계층 선언도 함께 넣어야 한다.

관계의 방향이 뒤집힌 트리플을 SHACL로 거르는 예는 [지식그래프 구축 과정 글](/kg-lifecycle-quality/)에서 다룬다.

## 마무리

저자 자리의 키워드가 조용히 연구자가 된 까닭은 `range`가 입력을 막는 대신 추론의 근거로 쓰였기 때문이다. 그 실수를 모순으로 드러내려면 연구자와 키워드가 겹칠 수 없다는 사실까지 OWL로 적어야 하고, 비어 있는 참여자는 그렇게 해도 드러나지 않는다.

세 언어 중에 고를 때는 기계가 무엇을 알아내야 하는지 보면 된다. 사실을 연결해 두기만 하면 RDF로 충분하고, 상위 범주까지 묶어서 찾으려면 RDFS가 필요하다. 조건에 따라 개체를 분류하거나 모순을 찾아야 한다면 OWL까지 쓴다. 빠진 값을 막는 일은 어느 쪽을 골라도 검증 단계에 남는다.

# Reference

- [[DSBA Study] Ontology & Knowledge Graph 3주차 S09. OWL 온톨로지 설계 실습](https://www.youtube.com/watch?v=Ec0qHh9pyYo)
- [RDF 1.1 Concepts and Abstract Syntax](https://www.w3.org/TR/rdf11-concepts/)
- [RDF Schema 1.1](https://www.w3.org/TR/rdf-schema/)
- [OWL 2 Web Ontology Language Primer](https://www.w3.org/TR/owl2-primer/)
- [OWL 2 Structural Specification and Functional-Style Syntax](https://www.w3.org/TR/owl2-syntax/)
- [Shapes Constraint Language (SHACL)](https://www.w3.org/TR/shacl/)
