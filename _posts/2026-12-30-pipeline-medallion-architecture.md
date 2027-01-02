---
title: "[Data Pipeline] LINE Plus QA 데이터 파이프라인으로 알아보는 Medallion Architecture"
date: 2026-12-30 22:57:00 +0900
categories: [data-pipeline, concept]
tags: [data-pipeline, medallion-architecture, data-quality, lakehouse]
excerpt: "데이터를 Bronze, Silver, Gold로 나누는 이유와 계층 사이에서 지켜야 할 약속, 계층이 늘면서 생기는 비용을 LINE Plus 사례로 정리한 글"
summary:
  - "Medallion Architecture는 데이터를 Bronze(원본), Silver(검증), Gold(활용) 계층으로 나눠 품질과 구조를 단계적으로 높인다."
  - "LINE Plus는 덜 저장된 원본을 Silver가 읽지 않도록 파일을 저장하는 순서를 정했다."
  - "Silver에 공통 구조를 만들어 두면 알림과 대시보드가 원본을 다시 해석하지 않고 같은 데이터를 쓴다."
  - "계층마다 복제본과 처리 시간이 늘기 때문에, 작은 플랫폼에서는 Silver와 Gold를 합치기도 한다."
---

## "테스트 0건"으로 기록된 실행

매일 도는 자동화 테스트의 결과를 성공 몇 건, 실패 몇 건으로 요약해서 저장한다고 해보자.
당장 알림을 보내기에는 충분하지만, 나중에 실행 환경별로 실패 원인을 비교하고 싶어지면 요약에는 그 답이 없을 수 있다.
수집을 시작할 때부터 앞으로 필요한 정보를 모두 정해 두기는 어렵기 때문이다.

LINE Plus 김유빈 님의 [Medallion 아키텍처로 QA 데이터 파이프라인 만들기](https://techblog.lycorp.co.jp/ko/medallion-qa-test-data)가 이 문제를 다룬다.
나도 이 글을 읽다가 Medallion Architecture를 알게 되었고, 여기서는 그 사례를 따라가면서 Databricks 문서와 비판하는 글을 함께 정리했다.
구현 과정은 원 글에 훨씬 자세히 나오니 먼저 보고 오는 것을 추천한다.

데이터를 세 계층으로 나누는 구조 자체는 단순하다.
하지만 파일이 일부만 저장된 채 다음 단계가 시작되거나, 결과 보고서가 없는 실행이 "테스트 0건"으로 기록되면 계층을 나눠 놓고도 잘못된 결과를 믿게 된다.
LINE Plus는 이 두 상황을 계층 사이의 약속으로 막았다.

## Bronze, Silver, Gold의 역할

Medallion Architecture는 데이터를 세 계층으로 나누고, 계층을 지날 때마다 품질과 구조를 조금씩 높이는 설계 패턴이다.
원본을 먼저 보존하고, 공통 구조로 정리한 다음, 목적에 맞게 가공한다.

![데이터 소스에서 들어온 데이터가 원본을 보존하는 Bronze, 검증과 정제를 맡는 Silver, 목적별로 가공하는 Gold를 차례로 지난다](/assets/images/posts/data-pipeline/line-medallion-layers.png)

오른쪽 계층으로 갈수록 데이터의 쓰임이 구체적이다. 출처: [LINE Plus 기술 블로그](https://techblog.lycorp.co.jp/ko/medallion-qa-test-data)
{: .image-source}

Bronze, Silver, Gold라는 이름은 저장 위치보다 데이터의 품질 상태를 가리킨다.
그래서 어떤 테이블이 Silver에 있다고 하면, 검증을 거쳤지만 아직 특정 업무에 맞춰 집계하지는 않은 데이터라고 짐작할 수 있다.

| 계층 | 하는 일 | LINE Plus 사례 |
|---|---|---|
| Bronze | 원본을 형식 그대로 쌓고, 재처리와 감사에 쓰도록 보관 | GitHub Actions 아티팩트 ZIP과 manifest |
| Silver | 스키마 적용, 중복 제거, 타입 변환, 조인 | 실행 정보, 테스트별 결과, 원본 위치를 담은 데이터셋 3개 |
| Gold | 업무 목적에 맞춘 모델링과 집계 | 공통 포맷으로 가공한 Slack 알림 |

Bronze에서는 정제를 거의 하지 않는다.
Databricks는 필드 대부분을 문자열이나 `VARIANT`, binary로 저장하라고 권하는데, 원천의 스키마가 갑자기 바뀌어도 데이터를 잃지 않으려고 그렇게 한다.
수집 단계에서 Silver로 바로 쓰는 방식을 권하지 않는 이유도 비슷하다. 스키마가 바뀌거나 손상된 레코드가 들어오면 쓰기 자체가 실패할 수 있다.

Bronze가 있으면 뒤 계층이 잘못되어도 원천 시스템을 다시 읽지 않고 새로 만들 수 있다.
**변환 규칙은 나중에 고칠 수 있지만 남기지 않은 원본은 원천에서도 사라지면 되살릴 수 없기 때문에, Bronze는 정제보다 보존을 우선한다.**

Silver에는 검증을 마친 상세 데이터를 둔다.
Databricks는 집계하지 않은 레코드를 Silver에 적어도 한 벌은 남기라고 한다.
그런데 Silver가 원본을 읽기 시작하려면, Bronze에 저장이 정말 끝났는지부터 알 수 있어야 한다.

## Manifest를 이용한 계층 간 완료 표시

파일 여러 개를 저장하는 도중에 다음 단계가 시작되면, Silver는 일부만 있는 원본을 읽고도 정상 결과를 만들 수 있다.
LINE Plus는 이걸 막으려고 저장 순서를 정했다.
원본 ZIP과 메타데이터 파일을 먼저 저장하고 검증한 뒤, 파일 목록과 크기, 해시값을 담은 manifest를 마지막에 올린다.
manifest가 없으면 Silver는 그 자료를 완료된 입력으로 보지 않는다.

![Bronze 수집기가 원본과 수집 목록을 저장한 뒤 Pulsar로 메시지를 보내고, Silver 소비자가 원본을 읽어 결과를 저장한 다음 ACK를 보낸다](/assets/images/posts/data-pipeline/line-bronze-silver-flow.png)

수집 목록(manifest)을 올린 뒤에야 메시지를 보내므로 Silver는 저장이 끝난 원본만 읽는다. 출처: [LINE Plus 기술 블로그](https://techblog.lycorp.co.jp/ko/medallion-qa-test-data)
{: .image-source}

Silver도 같은 방식을 쓴다. 데이터셋 3개를 저장하고 검증한 다음 `complete.json`을 마지막에 올리고, Gold는 이 표시를 확인한 결과만 가져간다.

### Silver의 원본 검증 절차

manifest에 적힌 값은 Silver가 원본을 읽을 때 다시 대조한다.
원 글에는 manifest의 전체 내용이 나오지 않아서, 글에서 설명한 항목으로 짧게 만들어 봤다. 필드 이름은 예시다.

```json
{
  "run_id": "1001",
  "run_attempt": 1,
  "files": [
    {"name": "qa-test-data.zip", "size": 48213, "sha256": "9f2c41d7..."},
    {"name": "run.json", "size": 512, "sha256": "44136fa3..."}
  ]
}
```

Silver는 이 목록으로 세 가지 상황을 구분한다.

```python
import hashlib
import json
from pathlib import Path


class CorruptedInput(Exception):
    pass


def load_verified(folder: Path):
    manifest_path = folder / "manifest.json"
    if not manifest_path.exists():
        return None                       # 아직 저장 중이다. 오류가 아니다

    manifest = json.loads(manifest_path.read_text())
    for item in manifest["files"]:
        path = folder / item["name"]
        if not path.exists():
            raise CorruptedInput(f"{item['name']}: 파일 없음")
        data = path.read_bytes()
        if len(data) != item["size"]:
            raise CorruptedInput(f"{item['name']}: 크기 다름")
        if hashlib.sha256(data).hexdigest() != item["sha256"]:
            raise CorruptedInput(f"{item['name']}: 해시 다름")
    return manifest
```

모두 맞으면 변환을 시작하고, manifest가 없으면 아직 저장이 끝나지 않은 것이니 처리하지 않고 기다린다.
manifest는 있는데 파일이 없거나 크기와 해시가 다르면, 기다려도 해결되지 않는 손상이라 오류로 남긴다.
둘을 같은 실패로 다루면 저장이 조금 늦은 실행에도 장애 알림이 울린다.

다만 수집기가 중간에 멈춰서 manifest를 끝내 올리지 못하면 Silver에는 메시지도 오지 않아서, 그 실행이 빠졌다는 것을 알 수 없다.
그래서 테스트가 끝난 시각부터 정해 둔 시간이 지나도록 manifest가 없는 실행을 찾는 점검이 따로 필요하다.
기준 시간은 평소 수집에 걸린 시간을 재서 그보다 넉넉하게 잡는다.

### Outbox와 Idempotent Consumer를 닮은 메시지 처리

manifest까지 올렸어도 Silver에 알리는 메시지가 나가지 않으면 다음 단계는 시작되지 않는다.
원본 저장과 메시지 발행은 별개의 작업이라, 저장은 됐는데 발행만 실패할 수 있기 때문이다.
그래서 LINE Plus는 발행할 요청을 기록해 두고, 발행되지 않은 요청을 다시 시도한다.
같은 메시지가 두 번 올 수도 있는데, 이때 Silver는 같은 원본과 변환 규칙으로 만든 결과가 이미 있으면 검증한 뒤 재사용한다.

이미 만든 결과인지는 결과 ID로 알아본다.
LINE Plus는 결과 ID를 원본 버전과 변환 규칙으로 정한다고 설명하는데, 코드로 옮기면 이런 모양이 된다.

```python
def silver_result_id(source_sha256: str, rule_version: str) -> str:
    key = f"{source_sha256}:{rule_version}"
    return hashlib.sha256(key.encode()).hexdigest()[:16]


silver_result_id("9f2c41d7...", "junit-v1")   # 메시지가 두 번 와도 같은 ID
silver_result_id("9f2c41d7...", "junit-v2")   # 규칙을 고치면 다른 ID
```

메시지를 받은 시각이나 메시지 번호로 ID를 만들면, 같은 원본이 다시 올 때마다 새 결과가 생겨 버린다.
반대로 원본만으로 ID를 만들면 변환 규칙의 오류를 고쳐도 예전 결과를 계속 재사용하게 된다.

발행을 다시 시도하고 중복 메시지를 걸러내는 부분을 읽으면서 최근 소프트웨어 아키텍처를 공부하며 본 두 패턴이 떠올랐다.
Transactional Outbox는 보낼 메시지를 DB 변경과 같은 트랜잭션으로 기록해 두고 따로 전달하는 패턴이고, Idempotent Consumer는 같은 메시지를 여러 번 받아도 한 번 처리한 것과 결과가 같게 만드는 패턴이다.
LINE Plus 글에 패턴 이름이 나오지는 않지만, 이 둘에서 착안해 구현한 것 같다.
다만 원본 저장과 발행 기록을 한 트랜잭션으로 묶는다는 설명은 없어서, Outbox를 그대로 옮긴 구조라고 보기는 어렵다.

### 수집 완료와 테스트 성공의 구분

manifest가 있다는 건 처리할 자료가 준비됐다는 뜻이지, 테스트가 성공했다는 뜻은 아니다.
테스트가 실패했어도 결과 파일이 남아 있으면 Bronze는 그대로 보관한다. 실패한 실행의 자료야말로 원인을 분석할 때 필요하다.

값이 비어 있을 때도 테스트의 실패와 데이터 처리의 실패를 구분한다.
결과 보고서가 없거나 형식이 잘못됐으면 "테스트 0건"으로 기록하지 않고, 소요 시간이 없으면 0초 대신 `null`을 넣는다.
0으로 채우면 데이터를 처리하지 못한 문제가 정상 결과처럼 보이기 때문이다.
계층을 나누는 것만으로 품질이 올라가지는 않고, 이렇게 무엇을 다음 계층으로 넘길지 정해 둬야 한다.

### 검증에 실패한 데이터의 처리 범위

검증에 실패한 데이터를 어디까지 막을지도 정해야 한다.
LINE Plus는 필수 검증에 실패하면 그 실행을 정상 결과로 내보내지 않고 처리 기록을 따로 남긴다.
반면 Databricks 문서의 예시는 잘못된 레코드만 따로 격리하고 나머지는 Silver로 보낸다.

둘은 데이터 한 건이 빠졌을 때 나머지의 뜻이 달라지는지를 보고 고를 수 있다.
테스트 결과는 몇 건만 빠져도 성공률이 틀리기 때문에 실행 전체를 막는 편이 맞다.
서로 관계없는 이벤트 로그라면 한 건 때문에 전체를 멈추는 손해가 더 크니, 잘못된 레코드만 격리해도 된다.

레코드만 격리할 때는 격리한 비율을 함께 기록해야 한다.
예를 들어 평소 0.1%이던 비율이 어느 날 5%가 됐다면 몇 건의 오류라기보다 원천의 스키마가 바뀌었을 가능성이 크고, 이때는 전체를 멈추고 확인하는 편이 안전하다.

## Medallion의 적용 기준과 한계

여러 기능이 같은 데이터를 근거로 쓰고, 결과에서 원본으로 되돌아가 확인해야 할 때 이 구조가 잘 맞는다.
LINE Plus에서는 Slack 알림을 만드는 Gold와 OpenSearch 대시보드가 같은 Silver를 읽는다.
둘 다 JUnit XML을 다시 해석할 필요가 없다.
대시보드에서 확인이 필요한 실행을 찾으면 Bronze 원본이 보관된 위치로 이동해 살펴볼 수 있다.

![Bronze를 검증하고 구조화한 Silver를 Gold의 Slack 알림과 OpenSearch 대시보드가 함께 쓰고, Silver에서 Bronze 원본을 참조한다](/assets/images/posts/data-pipeline/line-silver-reuse.png)

대시보드는 Gold를 거치지 않고 Silver를 바로 읽는다. 출처: [LINE Plus 기술 블로그](https://techblog.lycorp.co.jp/ko/medallion-qa-test-data)
{: .image-source}

### 계층이 늘리는 비용

계층마다 데이터를 한 벌씩 더 저장하고, 단계를 지날 때마다 처리 시간이 붙는다.
배치로만 구성하면 운영 시스템이 쓰기에는 너무 느릴 수도 있다.
계층의 경계도 저절로 유지되지 않는다. Bronze를 정제된 데이터처럼 조회하거나 Silver에 업무 로직을 쌓기 시작하면, 계층마다 맡은 역할을 구분하기 어려워진다.

그래서 규모에 따라 계층을 줄이기도 한다.
Databricks도 이 구조를 권장할 뿐 필수로 두지는 않는다.
Teradata는 작은 플랫폼이라면 Silver와 Gold를 합치거나, 원천에서 싸게 다시 뽑을 수 있는 데이터는 Bronze를 생략하기도 한다고 설명한다.

### 원천으로 옮기는 정제 작업

InfoQ에 실린 Adam Bellemare의 글은 구조 자체를 비판한다.
Bronze를 만드는 사람은 원천 도메인의 전문가가 아닌데도 데이터의 의미를 되살리는 일을 떠맡는다고 지적한다.
그래서 정제와 스키마 작업을 원천 가까이로 옮기는 Shift Left를 제안한다.

![위쪽은 Data Lake 안에서 Bronze를 정제해 Silver를 만드는 구조, 아래쪽은 원천 옆의 Data Product에서 정제를 마치고 Stream과 Table로 내보내는 구조](/assets/images/posts/data-pipeline/infoq-shift-left.jpg)

위는 Data Lake 안에서 정제하는 방식, 아래는 정제를 원천 쪽으로 옮긴 방식이다. 출처: [InfoQ, Adam Bellemare](https://www.infoq.com/articles/rethinking-medallion-architecture)
{: .image-source}

이 방식은 원천 데이터를 가진 팀이 정제까지 맡아야 성립한다.
원천이 외부 서비스이거나 그 팀에 작업을 요청하기 어렵다면, 정제는 여전히 데이터를 받은 쪽의 일로 남는다.

## 마무리

테스트 결과를 요약만 남겼을 때 답하지 못하던 질문은, 원본이 Bronze에 있으면 변환 규칙을 새로 만들어 다시 물어볼 수 있다.
다만 그 원본이 끝까지 저장됐는지, 비어 있는 값을 어떻게 넘길지는 계층 이름이 정해 주지 않아서 파이프라인을 만드는 쪽이 따로 약속해야 한다.

계층을 몇 개 둘지 고민된다면 아래 질문부터 확인해 볼 만하다.

- 원천에서 같은 데이터를 다시 받을 수 있는가?
- 같은 정제 결과를 쓰는 기능이 둘 이상인가?
- 각 계층이 무엇을 보장하는지 한 문장으로 말할 수 있는가?

---

# Reference

- [LINE Plus: Medallion 아키텍처로 QA 데이터 파이프라인 만들기](https://techblog.lycorp.co.jp/ko/medallion-qa-test-data)
- [Databricks Docs: What is the medallion lakehouse architecture?](https://docs.databricks.com/aws/en/lakehouse/medallion)
- [Teradata: What Is Medallion Architecture?](https://www.teradata.com/insights/data-architecture/what-is-medallion-architecture)
- [InfoQ: The End of the Bronze Age: Rethinking the Medallion Architecture](https://www.infoq.com/articles/rethinking-medallion-architecture)
