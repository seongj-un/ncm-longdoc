# 변경 기록

## 0.1.0 (미출시)

- 긴 문서 쓰기 스킬 `/ncm-longdoc:write`: L1 계획(메인 세션), L2 섹션 요지와 L3 섹션 본문(서브에이전트 병렬), 일관성 검수 후 지적된 섹션만 재작성.
- `levels 2|3|4`, `fast`(검수 생략), `review-plan`(계획 확인), 같은 run-id로 이어서 하기.
- 서브에이전트 `section-gist`, `section-writer`, `consistency-reviewer`.
- 한국어 작성 지침 `skills/write/references/korean-style.md`.
- 조립·재개·시간 기록 스크립트 `scripts/ncm.sh`(의존성 없음, macOS 기본 bash 3.2와 Linux).
- 평가 스크립트 `eval/`: 한국어 요청 3개, 플러그인 없이 쓰기(A), levels 3 + 검수(B), fast(C) 비교와 쌍대 심사.
- 저장소 자체가 Claude Code 마켓플레이스(`ncm-longdoc`).
- 알려진 한계: 읽기·요약은 아직 없음, Windows 미지원(2단계), 한국어 문체 지침만 있음.
