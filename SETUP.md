# Herdr Craft 설치 안내 (Claude Code 세션용)

이 문서는 **설치할 컴퓨터에서 도는 Claude Code 세션**이 읽고 그대로 따라 하도록 썼습니다. 각 단계의 확인 조건을 통과해야 다음 단계로 넘어갑니다. 사용자의 기존 파일이나 설정을 덮어써야 하는 상황이면 멈추고 사용자에게 물어보세요.

전체 흐름:

1. 준비물 확인
2. Herdr 설정 폴더에 이 저장소 받기
3. Claude Code statusline 연결
4. 레이아웃 켜기와 검사
5. 동작 확인

---

## 0. 준비물

아래 명령이 모두 실행돼야 합니다. 하나라도 없으면 사용자에게 알리고 멈추세요.

```sh
herdr-app --version     # Herdr 데스크톱 앱
hc --version            # herdr-core (Herdr 앱과 함께 설치됨)
node --version          # statusline 실행용 Node.js
git --version
claude --version        # Claude Code
```

- macOS에서 `/usr/bin/git`이 Xcode 라이선스 동의 문제로 실행되지 않으면 `/Library/Developer/CommandLineTools/usr/bin/git`을 쓰거나, 사용자에게 `sudo xcodebuild -license`를 실행해 달라고 하세요.
- Windows에서 `node`를 PATH에서 찾을 수 없으면 `C:/Program Files/nodejs/node.exe`처럼 전체 경로를 씁니다.

## 1. Herdr 설정 폴더 찾기

Herdr 설정 폴더(이하 `HOME_DIR`)는 보통 아래 위치입니다.

- 환경 변수 `HERDR_APP_HOME`이 있으면 그 경로
- 없으면 `~/.config/herdr-app` (Windows는 `C:/Users/<사용자>/.config/herdr-app`)

`herdr-app --help` 출력 맨 아래의 `Home:` 줄로도 확인할 수 있습니다.

## 2. 저장소를 설정 폴더에 받기

이 저장소는 설정 폴더 **안에서 그대로** git으로 관리합니다. `.gitignore`가 이 디자인 파일만 추적하기 때문에 사용자의 다른 레이아웃, mod, 설정은 건드리지 않습니다.

```sh
cd "$HOME_DIR"
git init -q   # 이미 다른 git 저장소면 멈추고 사용자에게 물어볼 것
git remote add origin https://github.com/insung52/Herdr-Craft.git
git fetch -q origin
```

**덮어쓰기 확인(필수)**: 받을 파일 중 이미 같은 이름으로 있는 파일이 있는지 확인합니다.

```sh
git ls-tree -r --name-only origin/master | while read f; do [ -e "$f" ] && echo "EXISTS $f"; done
```

- `EXISTS`가 하나라도 나오면 멈추고 사용자에게 그 목록을 보여 주세요.
- Windows PowerShell에서는 `git ls-tree -r --name-only origin/master | ForEach-Object { if (Test-Path $_) { "EXISTS $_" } }`로 확인합니다.

아무것도 나오지 않을 때만 파일을 꺼냅니다.

```sh
git checkout -q -f -b master origin/master
```

## 3. Claude Code statusline 연결

HUD는 statusline이 Herdr 터미널에 붙이는 라벨을 읽습니다.

### 3-1. 라벨 규약

다른 statusline과 합칠 때 이 규약만 지키면 됩니다. statusline이 실행될 때 환경 변수 `HC_TERMINAL_ID`가 있으면(= Herdr 터미널 안이면) 아래 라벨을 붙입니다.

```sh
hc label "$HC_TERMINAL_ID" cc.model=<모델 표시 이름> cc.ctx=<컨텍스트 %> cc.five=<사용%>@<리셋 시각 ms> cc.seven=<사용%>@<리셋 시각 ms> cc.ver=<Claude Code 버전>
```

| 라벨 | statusline 입력 JSON | 쓰는 곳 |
|---|---|---|
| `cc.model` | `model.display_name` | HUD 아이템 이름, 에이전트 목록 |
| `cc.ctx` | `context_window.used_percentage` (반올림) | 경험치 바, 에이전트 얼굴의 내구도 바 |
| `cc.five` | `rate_limits.five_hour` → `"<used_percentage 반올림>@<resets_at를 ms로>"` | 허기 |
| `cc.seven` | `rate_limits.seven_day` → 같은 형식 | 체력 |
| `cc.ver` | `version` | (선택) 옛 버전 세션 표시 |

`claude/statusline.js`가 이 일을 이미 합니다. 값이 바뀔 때만 `hc`를 실행하고, 여러 세션이 본 한도 값을 파일 하나로 합칩니다.

### 3-2. 설정

`~/.claude/settings.json`에 `statusLine`이 **있는지 먼저** 확인합니다.

**`statusLine`이 없을 때**: 아래 항목을 추가합니다. JSON의 나머지 내용은 그대로 둡니다. 경로는 실제 `HOME_DIR` 절대 경로로 바꾸고, Windows에서도 `/`를 씁니다.

```json
"statusLine": {
  "type": "command",
  "command": "node \"<HOME_DIR>/claude/statusline.js\"",
  "padding": 1,
  "refreshInterval": 60
}
```

**`statusLine`이 이미 있을 때**: 덮어쓰지 말고 사용자에게 두 가지 중 무엇을 원하는지 물어보세요.

1. 이 저장소의 statusline으로 바꾸기. 기존 `statusLine` 값은 사용자에게 보여 주고 기록해 둡니다.
2. 기존 statusline 스크립트는 그대로 두고, 3-1의 라벨 규약만 추가하기. `claude/statusline.js`의 `sharedRateLimits`와 `publishToHerdr` 함수를 참고하세요.

statusline 설정은 Claude Code 세션을 새로 열면 적용됩니다.

## 4. 레이아웃 켜기와 검사

```sh
cd "$HOME_DIR"
for m in mc-agents mc-chrome mc-pane mc-spaces mc-status mc-tabs; do herdr-app check mods/$m; done
```

여섯 개 모두 `check passed`가 나와야 합니다. `WARN ... stranded script tasks` 같은 경고는 괜찮습니다.

- Windows PowerShell에서는 `foreach ($m in 'mc-agents','mc-chrome','mc-pane','mc-spaces','mc-status','mc-tabs') { herdr-app check mods/$m }`로 실행합니다.

켜기 전에 지금 쓰는 레이아웃 이름을 기록해 둡니다. 되돌릴 때 필요합니다.

```sh
herdr-app status        # "layout": "<지금 레이아웃>" 을 기록
herdr-app do layout.switch --name minecraft
herdr-app status        # "layout": "minecraft", "errors": [] 이어야 함
```

## 5. 동작 확인

`herdr-app shot shot.png`으로 화면을 찍어 확인하고 사용자에게 보여 주세요.

- 하단에 잔디 마당, 집, 나무가 있고, Claude 세션이 열려 있으면 고양이가 보여야 합니다.
- Herdr 터미널에서 Claude Code를 새로 열고 한 번 대화하면 HUD에 하트, 고기, 경험치 바, 모델 이름이 나와야 합니다.
  - 안 나오면 그 터미널에서 `hc --version`이 실행되는지 확인하세요(`hc`가 PATH에 있어야 합니다).
  - 3-2 설정 경로도 다시 확인하세요.
- 스크린샷에는 터미널 내용이 찍히니, 사용자에게 보여 주기만 하고 외부로 보내지 마세요.

## 알아 둘 것

- **집(하단 왼쪽) 메뉴**의 "복구"와 "리부트"는 원작자 컴퓨터의 별도 스크립트(`data/claude-restore/`)를 씁니다. 이 저장소에는 그 스크립트가 들어 있지 않습니다. 스크립트가 없으면 집 메뉴는 열리지 않고 백그라운드 작업도 돌지 않으니, 그대로 두면 됩니다.
- **낮/밤 버튼**은 `layouts/minecraft.json`의 배경 항목을 직접 고칩니다. 그래서 업데이트할 때는 `--autostash`를 붙여 이 변경을 잠시 치워 둡니다.

```sh
cd "$HOME_DIR" && git pull --autostash
```

- **글꼴**: Galmuri11은 `mods/mc-status/fonts`에 들어 있어 따로 설치하지 않아도 됩니다.

## 되돌리기

```sh
herdr-app do layout.switch --name <4단계에서 기록한 레이아웃>
```

statusline을 바꿨다면 `~/.claude/settings.json`의 `statusLine`을 원래 값으로 되돌리세요. 파일까지 지우려면 `HOME_DIR`에서 `git ls-files`에 나오는 파일과 `.git` 폴더를 지우면 됩니다. 지우기 전에 사용자에게 확인을 받으세요.

## Claude session restore (reboot recovery / restart outdated sessions)
Copy `claude-restore/*` to `~/.config/herdr-app/data/claude-restore/` on each computer (Windows uses the .ps1 files, macOS/Linux uses herdr-restore.py). The mc-status mod then snapshots sessions and offers the restore button. `map.json` is created locally and is not tracked.

