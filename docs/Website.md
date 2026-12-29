# usebackstage.app

Cloudflare Pages의 `usebackstage` 프로젝트에 `website/`의 정적 파일을 직접 배포한다. 앱의 설치 파일은 GitHub Releases에서 제공한다. 배포할 ZIP에는 프로젝트 소스나 macOS 앱을 넣지 않는다.

## 새 앱을 추가할 때

1. `Sources/Backstage/Models/Product.swift`의 `Product.catalog`에 앱 이름과 번들 ID, 분류, 설명을 추가한다. 분류와 설명에는 한국어 원문을 사용한다. 화면에서 표시할 때 현재 언어로 변환된다. 이름은 GitHub 저장소, ZIP, 앱 번들의 이름과 일치해야 한다.
2. `Sources/Backstage/Models/PortalStringsTable.swift`에 원문과 번역을 한 줄에 넣는다. 언어 순서는 한국어, 영어, 일본어, 중국어 간체, 중국어 번체, 독일어, 프랑스어, 스페인어, 러시아어다. 구분자는 `|`이고 삽입값은 `@`로 표시한다. 각 언어에서 값의 개수와 순서를 유지한다.
3. `website/icons/앱이름.webp`에 투명 배경의 256px 아이콘을 둔다. 없으면 생성 스크립트가 `/Applications/Backstage` 안의 해당 앱에서 아이콘을 찾아 sips와 cwebp로 변환한다. 추출하지 못하면 기본 아이콘이 표시된다.
4. 아래 명령으로 카탈로그와 사이트 ZIP을 생성한다. 목록과 설명 파일은 매번 생성하므로 직접 수정할 필요가 없다. 첫 화면에는 목록 끝의 최대 12개 아이콘이 표시되며 앱 탐색 영역에는 전체 목록이 나온다. 13개부터 앱 이름과 현재 언어·한국어·영어 설명으로 검색할 수 있다.

## 릴리스와 배포

```sh
swift test
python3 script/site.py --zip /tmp/usebackstage.zip
python3 -m http.server 4179 --bind 127.0.0.1 --directory website
```

ZIP은 기존 파일을 덮어쓰지 않는다. 새 이름을 지정하거나 `--zip`을 생략하면 된다. 버전은 `script/build_and_run.sh`의 앱 버전에서 가져온다. 공개 GitHub 릴리스에 같은 버전의 arm64 DMG와 업데이트 ZIP이 있는지, 설치 안내가 해당 배포판과 맞는지 확인한다. 번역 누락 경고를 점검한다. 사이트 설명은 방문자가 고른 언어, 영어, 한국어 순으로 표시한다.

로컬 미리보기에서 `?lang=zh-Hant`처럼 언어를 지정할 수 있다. 지정이 없으면 저장된 선택을 우선하고 브라우저 언어 목록을 따른다. 지원하지 않는 언어의 기본값은 영어다.

Pages 대시보드에서 새 프로덕션 배포를 만들어 ZIP을 올린다. 인증된 Wrangler 환경에서는 `npx wrangler@4 pages deploy website --project-name usebackstage --branch main`으로 배포할 수 있다. Git 푸시만으로 사이트가 바뀌지는 않는다.

## GitHub Actions 자동화

`.github/workflows/pages.yml`은 PR에서 카탈로그를 다시 생성하고 모든 앱의 아이콘과 9개 언어 설명을 검사한다. 새 아이콘은 `website/icons/<앱 이름>.webp` 경로로 Git에 포함한다. 누락이 있으면 배포 전에 실패한다.

저장소의 Actions secrets에 `CLOUDFLARE_ACCOUNT_ID`와 해당 계정의 Pages 편집 권한으로 제한한 `CLOUDFLARE_API_TOKEN`을 설정하면 공개 릴리스 발행 시 배포한다. 태그와 앱 버전이 일치하고 공개 DMG와 업데이트 ZIP이 SHA256SUMS에 기록된 해시와 일치해야 한다. 사전 릴리스는 배포하지 않는다. 설치 파일은 발행 전에 릴리스 초안에 추가한다. 사이트만 다시 배포할 때는 main에서 Backstage website 워크플로를 수동 실행한다. 배포 대상은 허용 목록으로 만든 ZIP 내용뿐이다.
