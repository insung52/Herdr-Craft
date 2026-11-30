# Herdr Craft

Herdr 데스크톱 앱(`herdr-app`)용 마인크래프트 풍 레이아웃입니다. Claude Code 세션 하나가 고양이 한 마리가 되어 하단 마당에서 뛰어다닙니다.

- **하단 마당**: 세션마다 고양이 한 마리가 있습니다.
  - 작업 중: 뛰어다님
  - 확인 끝남: 앉아 있다가 누움
  - 종료됨: zzz 하며 잠
  - 내 응답 필요: 선물을 들고 있음
  - 완료: 머리 위에 경험치 구슬
- **HUD**
  - 체력(하트): Claude 7일 사용 한도
  - 허기(고기): 5시간 사용 한도
  - 경험치 바: 지금 보고 있는 세션의 컨텍스트 사용량
  - 아이템 이름 자리: 모델 이름
  - 하트·고기 줄에 마우스를 올리면 사용 %와 리셋까지 남은 시간이 뜹니다.
  - 남은 시간에 비해 여유가 있으면 재생 효과, 모자라면 떨림과 독 효과가 나타납니다.
- **나머지 UI**: 사이드바, 탭, 에이전트 목록, 패널 헤더, 버튼을 돌 버튼과 직접 그린 픽셀 아이콘으로 바꿨습니다.
  - 기기 추가: 네더 포탈
  - 원격 기기: 엔더 진주
  - 설정: 제작대
  - 검색: 망원경
  - 파일: 상자
  - 변경 사항: 책과 깃펜
- **배경**: 하늘과 산이 터미널과 사이드바 뒤로 비칩니다. 낮/밤은 하단 오른쪽 버튼으로 바꿉니다.

체력, 허기, 경험치, 모델 이름은 **Claude Code statusline**이 Herdr 터미널에 붙여 주는 라벨에서 읽습니다. 그래서 레이아웃과 함께 `claude/statusline.js`도 설정해야 합니다. 설정하지 않아도 고양이는 나오지만 HUD는 비어 있습니다.

## 설치

**Claude Code 세션에게 이렇게 말하면 됩니다:**

> https://github.com/insung52/Herdr-Craft 의 SETUP.md 를 읽고 그대로 설치해 줘.

직접 설치하려면 [SETUP.md](SETUP.md)의 단계를 순서대로 따라 하세요.

## 들어 있는 것

| 경로 | 내용 |
|---|---|
| `layouts/minecraft.json`, `.svg` | 레이아웃과 미리보기 |
| `themes/minecraft.json` | 색 테마 |
| `mods/mc-status` | 하단 마당, 고양이, HUD, 낮/밤 버튼. 그림 생성 스크립트는 `art/gen_*.py` |
| `mods/mc-agents`, `mc-tabs`, `mc-pane`, `mc-spaces`, `mc-chrome` | 에이전트 목록, 탭, 패널 헤더, 스페이스 목록, 사이드바 |
| `claude/statusline.js` | Claude Code statusline. 터미널 아래 줄을 그리고 Herdr에 라벨을 보냅니다 |

## 라이선스와 출처

- 그림은 모두 직접 그린 픽셀아트입니다(`art/gen_*.py`로 생성). 마인크래프트 공식 에셋은 쓰지 않았습니다. Minecraft는 Mojang의 상표이며, 이 프로젝트는 Mojang·Microsoft와 관계가 없습니다.
- 글꼴 Galmuri11은 SIL Open Font License 1.1을 따릅니다(`mods/mc-status/fonts/LICENSE-Galmuri.txt`).
