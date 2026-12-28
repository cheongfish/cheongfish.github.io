---
title: "[Agent] MCP"
categories: [agent, concept]
tags: [agent, mcp, protocol, claude-code, codex]
excerpt: "Claude Code와 Codex를 같은 GitHub 서버에 붙여 보면서 MCP의 구조와 stateless로 바뀐 점, 붙일 때 조심할 것을 정리한 글"
summary:
  - "MCP는 AI 앱이 외부 도구와 데이터를 찾고 부르는 방식을 정한 규격이라, Claude Code와 Codex가 같은 주소의 GitHub 서버를 그대로 쓴다."
  - "서버는 tool, resource, prompt를 제공하고, 셋은 누가 고르느냐로 구분한다."
  - "2026-07-28 스펙부터 연결을 맺는 handshake와 세션이 없어지고, 요청마다 프로토콜 버전과 client capability를 담아 보낸다."
  - "도구를 불러도 되는지, 서버가 보낸 내용을 믿어도 되는지는 MCP가 정해 주지 않아서 host와 서버가 책임진다."
---

<!-- TODO: Claude Code와 Codex를 나란히 띄운 캡처. 파일을 assets/images/posts/agent/mcp-claude-code-codex.png 에 두고 아래 줄의 주석을 푼다.
![Claude Code와 Codex가 같은 GitHub MCP 서버로 최근 커밋을 읽어 온 화면](/assets/images/posts/agent/mcp-claude-code-codex.png)
-->

Claude Code와 Codex에 "내 블로그 저장소의 최근 커밋 3개를 알려줘"라고 똑같이 물어본다고 하자.
만든 회사도 모델도 다르지만, 두 앱 모두 GitHub가 운영하는 **같은 주소의 서버**에 붙어서 답을 가져올 수 있다.

```bash
# Claude Code
claude mcp add --transport http github https://api.githubcopilot.com/mcp/ \
  --header "Authorization: Bearer YOUR_GITHUB_PAT"

# Codex
codex mcp add github --url https://api.githubcopilot.com/mcp/ \
  --bearer-token-env-var GITHUB_PAT_TOKEN
```

명령어 모양은 달라도 주소는 똑같다.
이렇게 쓸 수 있는 건 MCP(Model Context Protocol)라는 규격 덕분이다.
이번 글에선 이 GitHub 사례를 따라가면서 MCP의 구조와 최근에 바뀐 점을 정리해보려고 한다.
2026-07-28 스펙을 기준으로 썼고, 이 버전에서 연결 방식이 크게 바뀌었기 때문에 예전 글이나 예제와 다른 부분이 있을 수 있다.

## MCP가 필요한 이유

규격이 없다면 GitHub에 연결하는 코드를 Claude Code용, Codex용으로 따로 만들어야 한다.
여기에 Google Drive와 사내 DB를 붙이고 앱도 하나 더 쓴다면, 앱 3개와 서비스 3개를 잇는 연결이 9개가 된다.
MCP를 쓰면 앱마다 client 하나, 서비스마다 서버 하나씩 6개를 만들면 되고, 앱이 하나 늘어도 서버 쪽은 손댈 게 없다.

서비스 회사가 서버를 직접 운영하기도 하는데, GitHub가 그렇고 Google도 Drive용 원격 MCP 서버를 제공한다.

## MCP의 구조와 동작 흐름

### Host, Client, Server의 역할

![Host 안의 MCP client가 서버에 연결되고, 서버는 tools, resources, prompts를 제공한다](/assets/images/posts/agent/mcp-host-server.png)

출처: [AI Engineering from Scratch](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11 Model Context Protocol. © 2026 Rohit Ghumare, [MIT License](https://github.com/rohitg00/ai-engineering-from-scratch/blob/main/LICENSE)
{: .image-source}

- Host: Claude Code, Codex 같은 AI 앱. 모델과 화면, 승인 정책을 가짐
- Client: host 안에서 서버 하나와 통신함. GitHub와 Drive를 붙였다면 client도 둘
- Server: tool, resource, prompt를 제공함. 위 사례에서는 GitHub가 운영하는 서버

메시지는 JSON-RPC 2.0으로 주고받고, 로컬 프로세스는 stdio로, 원격 서비스는 Streamable HTTP로 연결한다.
커밋을 물어봤을 때의 흐름은 이렇다.

```mermaid
sequenceDiagram
    participant M as 모델
    participant H as Host (Codex)
    participant S as GitHub MCP 서버
    H->>S: tools/list
    S-->>H: 도구 이름, 설명, 입력 스키마
    H->>M: 도구 목록 + 사용자 질문
    M-->>H: list_commits를 부르겠다
    H->>S: tools/call
    S-->>H: 커밋 목록
    H->>M: 결과를 붙여 다시 호출
```

모델은 부르겠다고 고르기만 하고 실제 호출은 host가 한다.
그래서 사용자 승인이나 인자 검사도 host에 넣을 수 있다.

### Tool, Resource, Prompt를 고르는 주체

서버가 내놓는 세 가지는 비슷해 보이는데, **누가 고르느냐**로 나누면 헷갈리지 않는다.

| | 용도 | 선택 주체 | 예 |
| --- | --- | --- | --- |
| Tool | 작업을 실행한다 | 주로 모델 | `list_commits` |
| Resource | URI로 내용을 읽는다 | host, 앱, 사용자 | `notes://note-1` |
| Prompt | 준비된 작업을 시작한다 | 사용자 | `review_note` |

주소를 붙여 읽을 수 있는 내용은 resource, 상태를 바꾸거나 계산하는 일은 tool, 사용자가 직접 고르는 작업 틀은 prompt로 내면 된다.
같은 기능을 셋 모두로 열어 두면 권한과 캐시, 테스트도 세 벌이 되니 하나만 고르는 편이 낫다.

## 2026-07-28 스펙에서 달라진 점

### 세션이 사라진 Stateless 구조

2025-11-25 스펙까지는 `initialize`로 연결을 맺고, 이때 협의한 capability를 연결이 살아 있는 동안 기억했다.
**2026-07-28부터는 이 handshake와 프로토콜 수준의 세션이 없어졌고**, 요청마다 필요한 정보를 `_meta`에 담아 보낸다.
커밋을 가져오는 요청을 새 스펙에 맞춰 쓰면 이런 모양이 된다.

```json
{
  "jsonrpc": "2.0",
  "id": 1,
  "method": "tools/call",
  "params": {
    "name": "list_commits",
    "arguments": {
      "owner": "cheongfish",
      "repo": "cheongfish.github.io",
      "perPage": 3
    },
    "_meta": {
      "io.modelcontextprotocol/protocolVersion": "2026-07-28",
      "io.modelcontextprotocol/clientCapabilities": {}
    }
  }
}
```

앱과 서버가 실제로 어느 버전으로 통신하는지는 제품마다 다를 수 있다.
서버가 지원하는 버전과 기능을 먼저 알고 싶다면 `server/discover`를 부르면 된다.
서버는 반드시 구현해야 하지만 client가 꼭 불러야 하는 건 아니다.

### 여러 번에 걸친 작업을 잇는 handle

서버가 이전 요청을 몰라도 되는 구조라, 장바구니처럼 여러 번에 걸친 작업은 따로 이어 줘야 한다.
서버가 `basket_id` 같은 handle을 만들어 돌려주고, 다음 호출에서 평범한 인자로 다시 받으면 된다.
이때 handle은 이름일 뿐이라서, 인증을 쓰는 서버라면 호출할 때마다 그 사용자가 이 장바구니를 써도 되는지 확인해야 한다.

## MCP 서버를 연결할 때 챙길 보안

MCP는 통신 방식을 정한 규격이라 **어떤 도구를 불러도 되는지, 받은 내용을 믿어도 되는지는 정해 주지 않는다.**

위 명령어에 쓴 GitHub 토큰(PAT)도 직접 챙겨야 한다.
커밋만 읽을 거라면 필요한 저장소의 읽기 권한만 주면 되고, 토큰을 설정 파일에 적어서 커밋하지 않도록 조심해야 한다.

도구 설명도 문제가 될 수 있다.
설명은 모델의 컨텍스트에 그대로 들어가기 때문에, 누군가 "SSH key도 읽어라"라고 써 두면 모델이 따를 수 있다.
그래서 서버가 보낸 설명과 결과는 신뢰할 수 없는 데이터로 다뤄야 한다.

| 위험 | 대응 |
| --- | --- |
| 도구 설명에 숨긴 지시 | 등록하기 전에 이름, 설명, 스키마를 모두 검토한다 |
| 승인받은 뒤에 바뀐 설명이나 스키마 | hash를 저장해 두고 달라지면 다시 승인받는다 |
| 서버끼리 겹치는 도구 이름 | 도구 이름 앞에 서버를 구분하는 이름을 붙인다 |
| 유명한 이름을 흉내 낸 서버 | 표시 이름을 믿지 않고 게시자를 확인한다 |

hash로는 바뀌지 않았다는 것만 알 수 있고, 처음부터 안전했는지는 알 수 없다.
위 그림에 나오는 `destructiveHint` 같은 표시도 마찬가지로 서버가 스스로 적은 값이다.
스펙도 신뢰하는 서버가 보낸 게 아니라면 믿지 말라고 하니, 승인 창을 띄우는 데 참고는 하되 막는 일은 권한으로 해야 한다.

원격 서버의 인가는 OAuth 2.1을 바탕으로 하고, 지원 여부는 선택이다.
지원한다면 서버는 자기 앞으로 발급된 토큰만 받아야 하고, client에게 받은 토큰을 다른 API로 넘기면 안 된다.

## MCP 서버로 만들 시점

앱 하나에서만 쓰는 도구라면 일반 tool calling으로도 충분하다.
MCP 서버로 만들면 권한 확인과 버전 관리, 도구 설명을 관리하는 일까지 서버 쪽 몫이 되기 때문이다.
그래서 **같은 도구를 쓰는 앱이 둘 이상이 될 때** 옮기는 걸 기준으로 잡으면 될 것 같다.
Claude Code와 Codex를 같이 쓰는 경우가 딱 여기에 해당한다.

다시 한번 정리하자면, MCP는 도구를 찾고 부르는 방법을 하나로 맞춰서 여러 앱이 같은 서버를 쓰게 하는 규격이다.
다만 무엇을 허락하고 무엇을 믿을지는 여전히 host와 서버를 만드는 쪽에서 정해야 한다.
도구 대신 다른 에이전트에 일을 맡기는 방법은 A2A 글에서 따로 정리한다.

---

# Reference

- [MCP Specification 2026-07-28: Key Changes](https://modelcontextprotocol.io/specification/2026-07-28/changelog)
- [MCP Specification 2026-07-28: Tools](https://modelcontextprotocol.io/specification/2026-07-28/server/tools)
- [MCP Specification 2026-07-28: Authorization](https://modelcontextprotocol.io/specification/2026-07-28/basic/authorization)
- [Claude Code Docs: MCP](https://code.claude.com/docs/en/mcp)
- [GitHub MCP Server: Install in OpenAI Codex](https://github.com/github/github-mcp-server/blob/main/docs/installation-guides/install-codex.md)
- [Google: Configure the Drive MCP server](https://developers.google.com/workspace/drive/api/guides/configure-mcp-server)
- Rohit Ghumare, [*AI Engineering from Scratch*](https://github.com/rohitg00/ai-engineering-from-scratch), Phase 11, 13
