---
title: "[Agent] 권한과 샌드박스"
date: 2026-12-28 23:26:29 +0900
categories: [agent, study]
tags: [agent, permission, sandbox, audit-log, security]
excerpt: "권한, 승인, 격리는 막는 것이 서로 다르다, 에이전트의 통제 계층과 실행 환경 정리"
summary:
  - "도구 노출, 권한 정책, 승인, sandbox, 검증은 막는 것이 달라서 하나가 다른 하나를 대신하지 못한다."
  - "도구 이름만으로는 권한을 정하기 어려워서 스크립트와 인자, 대상까지 좁힌다."
  - "정책은 호출할 때마다 다시 검사하고, 정책 서버가 응답하지 않으면 쓰기와 민감한 읽기는 거부한다."
  - "격리는 sandbox 종류보다 실제로 어디까지 닿는지를 먼저 확인한다."
---

## 허용 목록에 넣은 python3 하나

권한 정책은 에이전트가 할 수 있는 일을 제한하고, 실행 환경은 실수했을 때 피해가 번지지 않게 한다.

그런데 허용 목록에 `python3` 하나를 넣었을 뿐인데 사실상 무슨 코드든 실행할 수 있게 되기도 한다.
컨테이너 안에서 돌리는 것도 마찬가지라서, 무엇을 연결해 두었는지에 따라 격리됐다고 보기 어려울 수 있다.

## 에이전트를 통제하는 다섯 계층

| 계층 | 답하는 질문 | 보장하지 못하는 내용 |
| --- | --- | --- |
| 도구 노출 | 에이전트가 이 작업을 요청할 수 있나 | 노출한 도구가 안전한지 |
| 권한 정책 | 이 주체가 이 대상에 해도 되나 | 그 행동이 옳은지 |
| 승인 | 권한 있는 사람이 결과를 받아들였나 | 실행이 격리됐는지 |
| Sandbox | 실행된 코드가 어디까지 닿나 | 그 변경이 바람직한지 |
| 검증 | 결과가 약속을 지켰나 | 다음 행동까지 허가됐는지 |

**다섯 계층은 막는 것이 서로 달라서 하나가 다른 하나를 대신하지 못한다.**
허용 목록에 도구를 넣으면 승인 창은 줄지만, 그 도구가 엉뚱한 경로를 읽는 것까지 막지는 못한다.

## 권한 정책 설계

`python3`를 허용하면 임의의 Python 코드를 허용하는 셈이다.
그래서 스크립트와 인자까지 좁히거나 입력이 정해진 작은 도구로 바꾸고, 요청을 아래처럼 구조화해서 실행 전에 정책으로 판정한다.

```json
{
  "actor": "skill:release-readiness",
  "capability": "process.run",
  "argv": ["python3", "scripts/inspect_release.py", "--format", "json"],
  "cwd": "/workspace/project",
  "paths": ["scripts/inspect_release.py"],
  "network": [],
  "credentials": [],
  "side_effect": "read_only",
  "reason": "collect release evidence"
}
```

이 요청을 판정하는 규칙은 이렇게 쓸 수 있다.
`match`에 적은 값이 모두 같아야 규칙에 걸리고, `ask`를 `allow`보다 먼저 보며, 어느 규칙에도 걸리지 않으면 거부한다.

```json
{
  "ask": [
    {"id": "overwrite-needs-approval", "match": {"capability": "file.overwrite"}}
  ],
  "allow": [
    {"id": "inspect-release", "match": {
      "capability": "process.run",
      "argv": ["python3", "scripts/inspect_release.py", "--format", "json"],
      "network": [],
      "credentials": []
    }},
    {"id": "workspace-read", "match": {"capability": "file.read"}},
    {"id": "workspace-create", "match": {"capability": "file.create"}}
  ]
}
```

`paths`가 작업 디렉토리를 벗어나는지는 규칙보다 먼저 확인한다.
이 순서로 판정하는 짧은 Python 코드에 요청 여섯 개를 넣으면 이런 결과가 나온다.

```text
inspect_release.py        allow  inspect-release
python3 -c                deny   no matching rule
network added             deny   no matching rule
create report.md          allow  workspace-create
overwrite README.md       ask    overwrite-needs-approval
read ../secret.txt        deny   path outside workspace
```

`python3 -c`는 실행 파일이 같아도 인자가 달라서 거부되고, 허용한 스크립트도 네트워크를 요구하면 통과하지 못한다.
규칙에는 `side_effect`와 `reason`을 넣지 않았다.
두 값은 요청하는 쪽이 적은 설명이라서, `read_only`라고 적혀 있다고 믿고 허용하면 정책이 에이전트의 말에 기대게 되기 때문이다.
`network`와 `credentials`도 빈 배열로 적었다고 접속이 막히지는 않으니, 실제 차단은 뒤에서 볼 sandbox가 맡아야 한다.
`paths`도 에이전트가 적은 값을 그대로 쓰지 말고, 도구를 실행하는 쪽이 실제 인자에서 뽑아 채운다.

읽기와 쓰기 권한은 따로 주고, 위의 규칙처럼 쓰기 안에서도 새 파일을 만드는 것과 기존 파일을 덮어쓰는 것을 구분한다.
허용된 도구라도 인자가 다른 tenant를 가리키면 거부해야 하니 정책은 인자까지 봐야 한다.

어제 허용된 호출이라도 오늘 역할이 회수됐을 수 있어서 호출할 때마다 정책을 다시 검사한다.
사람의 승인을 받았어도 재시도할 때 또 검사한다.
정책 서버가 응답하지 않으면 상태를 바꾸는 작업과 민감한 읽기는 거부하는 쪽을 기본값으로 두는 게 안전하다.

### 사용자 위임과 에이전트 자체 권한

책(『AI Engineering from Scratch』)은 에이전트가 공용 서비스 계정으로 사용자를 흉내 내지 말고, 토큰 교환이나 claim으로 위임 관계를 남기라고 한다.
Microsoft Entra 문서는 이걸 두 방식으로 나눈다.
대화형 에이전트는 로그인한 사용자의 위임 권한으로 움직이고, 자율 에이전트는 사용자 없이 자기 identity로 토큰을 받는다.
어느 쪽이든 누구의 권한으로 움직였는지 기록에 남긴다.

### Claude Code의 여섯 가지 권한 모드

Claude Code는 얼마나 자주 물어볼지를 여섯 가지 모드로 나눠 두었다.
책의 설명에 공식 문서와 다른 부분을 덧붙이면 이렇다(2027-01-02 확인).

- `plan`: 책은 모든 행동을 실행 전에 검토한다고 하는데, 공식 문서를 보면 파일 읽기는 묻지 않는다. 파일 도구를 쓰는 편집은 보통 계획을 승인할 때까지 막히지만, 계획 중에 실행한 셸 명령이 파일을 바꿀 수는 있다.
- `default`: 책은 위험한 행동만 묻는다고 하는데, 공식 문서를 보면 파일 편집도 묻는다.
- `acceptEdits`: 책은 파일 쓰기만 자동이고 셸과 네트워크는 묻는다고 하는데, 공식 문서를 보면 작업 디렉토리 안에서는 `mkdir`, `mv`, `rm` 같은 파일 시스템 명령도 묻지 않는다.
- `auto`: 책은 별도 classifier 모델이 행동마다 검토한다고 하는데, 공식 문서를 보면 읽기 전용 작업과 작업 디렉토리 안의 파일 편집은 대부분 자동으로 승인하고 나머지를 classifier에 보낸다.
- `dontAsk`: 묻지 않고, 미리 허용하지 않은 것은 거부한다.
- `bypassPermissions`: 책은 전부 승인한다고 하는데, 공식 문서를 보면 `ask` 규칙에 걸린 도구와 홈 디렉토리 같은 치명적인 경로의 `rm`은 기본적으로 예외이고 deny 규칙은 그대로 막는다.

이름이 `default`라고 해서 항상 이 모드로 시작하지는 않는다.
v2.1.283부터는 터미널과 VS Code의 대화형 세션이 따로 설정하지 않으면 `auto`로 시작하고, `auto`를 쓸 수 없을 때 `default`로 돌아간다.

`auto`로 들어가면 `Bash(python*)`처럼 임의 코드를 실행할 수 있는 넓은 허용 규칙은 적용되지 않고, `Bash(npm test)`처럼 좁은 규칙만 남는다.
그래도 책은 classifier가 행동을 하나씩 판정하기 때문에, 각각은 안전해 보여도 합치면 유출이 되는 흐름은 놓칠 수 있다고 본다.
그래서 예산 한도, 허용 목록, 격리와 함께 쓴다.

## Sandbox의 종류와 격리 범위

| 경계 | 격리 대상 | 추가 차단이 필요한 대상 |
| --- | --- | --- |
| 프로세스 내부 검사 | 앱의 데이터 구조 | 같은 프로세스의 버그와 임의 코드 |
| 제한된 subprocess | 환경 변수, 작업 디렉토리, timeout, 출력 | 커널, 호스트 파일, 네트워크 |
| Container | 파일 시스템과 프로세스 namespace | 공유 커널, 호스트 mount, Docker daemon |
| MicroVM | 별도 커널과 가상 하드웨어 | 잘못 연결한 mount, credential, 네트워크 |

### 파일, 네트워크, Secret, 한도 점검 항목

호스트의 Docker socket과 홈 디렉토리를 연결한 컨테이너는 격리됐다고 보기 어렵다.
**그래서 어떤 sandbox를 쓰는지보다 mount, credential, 네트워크가 어떻게 연결돼 있는지를 먼저 봐야 한다.**

- 파일: `..`이나 symlink로 벗어날 수 있으니 경로를 실제 위치로 풀어서 확인한다.
- 네트워크: 파일을 격리해도 HTTP, DNS, Git remote로 데이터가 나갈 수 있어서, 허용 목록에 더해 redirect와 DNS까지 막아야 한다.
- Secret: 환경 변수를 통째로 넘기지 않고 필요한 것만 넘긴다. credential은 짧게 만료되는 것을 필요한 도구에만 넣는다.
- 한도: 시간, 메모리에 더해 반복 횟수와 비용도 제한한다. 반복 루프는 짧은 시간 한도가, 느린 누수는 하루 한도가 잡아 준다.

여러 에이전트가 동시에 작업하면 worktree를 나눠 같은 파일을 고치지 않게 한다.
그래도 서로 맞지 않는 설계는 나올 수 있어서 공유 인터페이스는 시작 전에 합의한다.

외부에 이미 반영된 변경은 sandbox를 지워도 남기 때문에, 되돌리는 절차가 따로 필요하다.

### 경로 검사 코드와 검사 뒤에 남는 틈

앞의 정책 예제에서 경로는 이 함수로 확인했다.

```python
def inside(root, path):
    root = os.path.realpath(root)
    target = os.path.realpath(os.path.join(root, path))
    return os.path.commonpath([root, target]) == root
```

`realpath`는 `..`과 symlink를 모두 풀어 준다.
그래서 작업 디렉토리 안의 `notes.txt`가 바깥의 `secret.txt`를 가리키는 symlink여도 거부된다.
문자열이 `/workspace/project`로 시작하는지만 보면 `/workspace/project-backup/a`도 통과하기 때문에, 마지막 줄은 경로 단위로 비교한다.

하지만 검사와 파일 열기 사이에는 틈이 있다.
`notes.txt`가 평범한 파일일 때 검사하고, 열기 직전에 바깥을 가리키는 symlink로 바꾸면 검사 결과는 `True`인데 읽힌 내용은 `secret.txt`의 것이었다.
같은 디렉토리에 쓸 수 있는 다른 프로세스가 있다면 이 틈이 문제가 된다.
Linux에서는 `openat2`의 `RESOLVE_BENEATH`로 경로를 푸는 일과 여는 일을 한 번에 맡길 수 있고, 작업 디렉토리 밖의 파일을 애초에 mount하지 않으면 틈이 생겨도 그 파일까지는 닿지 않는다.

### 네트워크 정책의 선택 조건

네트워크는 무엇에 접속해야 하는지에 따라 정한다.
로컬 분석이나 테스트라면 전부 막는 편이 맞고, 대신 의존성을 미리 받아 둬야 한다.
정해진 API나 저장소에만 접속한다면 허용 목록을 쓰는데, scheme, host, port까지 구분하고 redirect는 따라가기 전에 다시 검사한다.
나가는 통신을 감사해야 한다면 proxy를 거치게 하고 그만큼 늘어나는 인프라를 감수한다.
제한 없는 접속은 쓰고 버리는 연구 환경 정도에만 맞고, 유출 위험이 가장 크다.

허용한 곳으로 나가는 유출은 이 방법으로도 막지 못한다.
Git 저장소에 push할 수 있게 열어 두었다면 그 저장소로 비밀값을 올릴 수도 있으니, 애초에 에이전트가 비밀값을 읽지 못하게 하는 쪽을 함께 챙긴다.

## 감사 로그의 필수 항목

호출마다 누가, 무엇을, 왜 했고 언제 어떻게 됐는지를 남긴다.

- 주체: 인증된 주체, 발급자, 사용자나 tenant
- 도구: 도구 이름, 연결된 backend, 도구 설명의 고정 버전
- 판정: 정책 판정과 이유
- 결과: 시각, request ID와 trace ID, 지연 시간, 결과 종류

프롬프트를 얼마나 남길지는 책에서도 장마다 다르다.
한쪽은 개인정보 때문에 hash만 남기라고 하고, 다른 쪽은 원문을 외부 저장소에 두고 참조만 남기라고 한다.
hash만으로는 에이전트가 무엇을 보고 판단했는지 알 수 없으니, 나중에 원인을 찾아야 한다면 후자가 맞아 보인다.

## 마무리

권한 정책은 할 수 있는 일을 좁히고 sandbox는 실수의 피해를 가두지만, 둘 다 결과가 바람직한지까지는 알려 주지 않아서 승인과 검증이 따로 필요하다.
설정을 점검할 때는 도구나 sandbox의 이름보다 실제로 어디까지 닿는지를 본다.
허용한 스크립트와 인자, 컨테이너에 연결된 mount와 credential, 네트워크가 확인할 대상이다.
외부에 이미 반영된 변경은 이렇게 막아도 되돌아오지 않으니, 누구의 권한으로 무엇을 했는지 남기고 되돌리는 절차도 따로 둔다.

---

# Reference

- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 13 Skill Permissions, Sandboxes, and Trust, Stateless MCP Gateways and Registry Admission, MCP Authorization / Phase 14 Delegate Agent Work with Isolation and Merge Contracts, Prompt Injection and the PVE Defense / Phase 15 Permission Modes for Autonomous Agents, Action Budgets / Phase 17 Security
- [Claude Code Docs: Permission modes](https://code.claude.com/docs/en/permission-modes)
- [openat2(2), Linux manual page](https://man7.org/linux/man-pages/man2/openat2.2.html)
- [Microsoft Entra Agent ID: OAuth protocols](https://learn.microsoft.com/entra/agent-id/agent-oauth-protocols)
