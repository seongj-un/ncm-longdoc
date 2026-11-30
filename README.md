# ncm-longdoc

긴 문서를 더 빠르게 쓰는 Claude Code 플러그인입니다. 글을 앞에서부터 한 번에 이어 쓰지 않고, 계획 -> 섹션별 요지 -> 섹션별 본문 순서로 내려가며 같은 단계의 섹션을 서브에이전트가 동시에 씁니다. 마지막에 일관성을 검수하고 문제가 있는 섹션만 고칩니다. 지금은 한국어 문서와 쓰기 기능만 지원합니다(읽기와 요약은 다음 단계).

## 설치

```
/plugin marketplace add seongj-un/ncm-longdoc
/plugin install ncm-longdoc@ncm-longdoc
```

셸에서는 `claude plugin marketplace add seongj-un/ncm-longdoc` 와 `claude plugin install ncm-longdoc@ncm-longdoc` 입니다. 저장소를 내려받아 시험할 때는 `claude --plugin-dir <저장소 경로>` 로 바로 불러올 수 있습니다.

## 사용

```
/ncm-longdoc:write 사내 개발자용 알림 시스템 설계 문서를 약 8천 자로 써 줘. 독자는 백엔드 개발자, 합니다체. 출력 파일 ./notify-design.md
```

"긴 문서(보고서, 설계 문서, 가이드, 제안서)를 써 달라"고 말하면 Claude가 스스로 이 스킬을 고르기도 합니다.

### 분량에 따라 경로를 고릅니다
병렬 절차에는 계획과 요지 단계의 고정 시간(측정에서 약 80~115초)이 있어서, 짧은 문서는 한 번에 쓰는 편이 더 빠르고 품질도 낮지 않았습니다. 그래서 스킬이 예상 분량으로 경로를 고릅니다.

| 예상 분량(공백 포함) | 경로 |
| --- | --- |
| 1만 5천 자 미만 | 병렬 절차 없이 한 번에 직접 씁니다 |
| 1만 5천 ~ 2만 5천 자 미만 | 병렬 절차, `levels 2` |
| 2만 5천 자 이상 | 병렬 절차, `levels 3` |

경계값은 `eval/RESULTS.md`의 측정(한 번에 쓰기 약 8.6~11초/천 자, 병렬 절차 고정 시간)에서 나온 추정이며, 재측정으로 바꿉니다. 값은 `skills/write/SKILL.md`의 표 한 곳에만 있습니다. 사용자가 명시하면 표보다 우선합니다(`parallel`, `levels N`).

요청 문장 안에서 다음을 알아듣습니다.

- 출력 파일: 기본 `./<제목>.md`
- `levels 2|3|4`: 요지 단계 생략(2), 기본(3), 본문을 문단 개요로 쓰고 문단을 병렬로 채움(4, 대략 3만 자 이상의 매우 긴 문서용).
- `parallel`: 짧은 문서에서도 병렬 절차를 씁니다.
- `fast` / `review`: 일관성 검수를 끄거나 켭니다.
- `review-plan`: 계획을 보여 주고 한 번 확인받은 뒤 진행합니다.
- `notes-appendix`: 확인이 필요한 항목을 문서 끝 부록으로 넣습니다. 기본은 본문에 넣지 않고 `.ncm/<run-id>/notes.md`에 모아 알려 줍니다.
- 분량, 독자, 문체, 자료 파일 경로

분량은 섹션 작업자가 목표의 ±15% 안으로 맞춥니다(`scripts/ncm.sh count`로 글자 수를 세어 확인). 문체는 계획에서 정한 하나로 고정합니다.

작업 중간 결과는 현재 폴더의 `.ncm/<run-id>/`에 파일로 남습니다. 중간에 끊겼거나 일부 섹션이 실패했다면 같은 run-id를 말해 다시 부르면 이미 있는 파일은 건너뛰고 빠진 부분만 이어서 합니다. `.ncm/`은 `.gitignore`에 넣어 두는 것을 권합니다.

끝나면 섹션 수, 단계별 시간, 서브에이전트 호출 수, 실패 항목, 검수에서 고친 섹션 수, 출력 파일을 한 줄로 알려 줍니다.

## 권한

조립, 기록, 글자 수 세기에 쓰는 스크립트(`scripts/ncm.sh`)를 실행할 때 Claude Code가 권한을 물을 수 있습니다. 서브에이전트가 끝난 뒤 이어지는 단계에서는 스킬이 준 일회성 허용이 사라져 확인이 다시 뜰 수 있으니, 설치된 플러그인 폴더의 `scripts/ncm.sh`를 허용 규칙(`permissions.allow`의 `Bash(<설치 경로>/scripts/ncm.sh *)`)에 넣어 두면 편합니다. 비대화 실행(`claude -p`)에서는 `--allowedTools "Bash(<플러그인 경로>/scripts/ncm.sh *)"` 와 파일 쓰기를 허용하는 `--permission-mode acceptEdits` 가 필요합니다(`eval/run_gen.sh` 참고). 섹션 작업자 에이전트는 Bash 도구를 갖지만 프롬프트로 `ncm.sh count` 하나만 쓰게 제한되어 있고, 실제 제한은 위의 허용 규칙이 합니다. 규칙에 없는 명령은 권한 확인에 걸립니다.

## 속도와 품질 선택

작업자와 검수 에이전트는 기본으로 현재 세션의 모델을 그대로 씁니다(`model: inherit`, 품질 우선). 더 빠르고 가볍게 쓰고 싶다면 `agents/section-writer.md`의 `model`을 `sonnet`이나 `haiku`로 바꾸는 방법이 있지만, 기본값은 바꾸지 않았습니다. 동시에 도는 서브에이전트는 한 세션에 기본 20개까지입니다(`CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`). 구독 한도는 서브에이전트 호출 수만큼 더 빨리 쓰입니다.

## NCM과의 관계

NCM(Next-Concept Modeling: Fast, Parallel Coarse-to-Fine Text Generation, Stanford Hazy Research, 2026-10, arXiv 2610.14162, github.com/HazyResearch/ncm)은 글을 앞에서부터 토큰 하나씩 쓰지 않고, 거친 개념에서 세부로 단계를 내려가며 만들고, 같은 단계 안의 모든 위치를 앞 단계들만 보고 동시에 만드는 생성 방식입니다. 순차 단계 수가 글 길이가 아니라 단계 수에 비례합니다.

이 플러그인은 **NCM 모델을 쓰지 않습니다.** 공개된 NCM 체크포인트는 대화, 지시 수행, 한국어를 하지 못하는 연구용 모델이고 GPU가 필요합니다. 여기서는 NCM을 구현한 것이 아니라, NCM의 coarse-to-fine 병렬 생성 아이디어를 Claude Code의 서브에이전트 병렬 실행으로 옮겨 적용했습니다. 계획이 L1, 섹션 요지가 L2, 본문이 L3이고, 같은 단계의 섹션 작업자는 앞 단계 결과만 보고 서로의 결과는 보지 않습니다.

## 한계

- 섹션 사이의 일관성은 L1 계획과 L2 요지의 품질, 그리고 검수 단계에 달려 있습니다.
- 서브에이전트 호출 수만큼 사용량이 늘어납니다. 짧은 글에는 한 번에 쓰는 편이 낫습니다.
- Windows는 지원하지 않습니다(2단계에서 다룹니다). macOS와 Linux의 bash에서 동작합니다.
- 읽기와 요약은 아직 없습니다.

## 개발

```
bash tests/test_ncm.sh       # 조립 스크립트 시험(순수 셸)
bash tests/test_install.sh   # 임시 HOME에 마켓플레이스 설치 시험(claude CLI 필요, 모델 호출 없음)
claude plugin validate .
```

평가 스크립트와 결과는 `eval/`에 있습니다. 라이선스는 MIT입니다.
