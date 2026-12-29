const copy = {
 en: [
 'Your Back apps, together.', 'Install, update and launch {n} Mac apps from one place.', 'Download for Mac', 'Quick start', 'Select an icon to explore the apps', 'Close',
 'Open the DMG and drag Backstage to Applications.',
 'Install GitHub CLI and run gh auth login in Terminal to download individual apps. You can manage local apps without signing in.',
 'Open Apps to install an app. Use Groups to launch a group together.',

 ],
 ko: [
 'Back 앱을 한곳에서.', '{n}개의 Mac 앱을 설치하고, 업데이트하고, 함께 실행하세요.', 'Mac용 다운로드', '사용 가이드', '아이콘을 눌러 앱을 살펴보세요', '닫기',
 'DMG 파일을 열고 Backstage를 응용 프로그램 폴더로 드래그하세요.',
 '개별 앱을 내려받으려면 GitHub CLI를 설치하고 터미널에서 gh auth login을 실행하세요. 로컬 앱은 로그인 없이 관리할 수 있습니다.',
 '앱 탭에서 필요한 앱을 설치하세요. 묶음 탭에서는 여러 앱을 한 번에 실행할 수 있습니다.',

 ],
 ja: [
 'Backアプリをひとつに。','{n}個のMacアプリをまとめてインストール、更新、起動。','Mac版をダウンロード','使い方','アイコンを選んでアプリをチェック','閉じる',
 'DMGを開き、Backstageを「アプリケーション」にドラッグします。',
 '個別のアプリを入手するにはGitHub CLIをインストールし、ターミナルで gh auth login を実行します。ローカルアプリの管理にログインは不要です。',
 '「アプリ」でアプリをインストールします。「グループ」では複数のアプリをまとめて起動できます。',

 ],
 'zh-Hans': [
 '一站管理 Back 应用','在同一处安装、更新和启动 {n} 款 Mac 应用。','下载 Mac 版','使用指南','点按图标了解各款应用','关闭',
 '打开 DMG，将 Backstage 拖到“应用程序”文件夹。',
 '要下载单独的应用，请安装 GitHub CLI 并在终端运行 gh auth login。管理本地应用无需登录。',
 '在“应用”中安装应用，在“分组”中成组启动应用。',

 ],
 'zh-Hant': [
 '集中管理 Back App','在同一處安裝、更新和啟動 {n} 款 Mac App。','下載 Mac 版','使用指南','點選圖示探索各款 App','關閉',
 '打開 DMG，將 Backstage 拖到「應用程式」資料夾。',
 '若要下載個別 App，請安裝 GitHub CLI 並在終端機執行 gh auth login。管理本機 App 無需登入。',
 '在「App」中安裝 App，在「群組」中一次啟動多個 App。',

 ],
 de: [
 'Alle Back-Apps an einem Ort.', '{n} Mac-Apps installieren, aktualisieren und gemeinsam starten.', 'Für Mac laden', 'Schnellstart', 'Apps entdecken', 'Schließen',
 'Öffne die DMG-Datei und ziehe Backstage in den Ordner „Programme“.',
 'Installiere GitHub CLI und führe im Terminal gh auth login aus, um einzelne Apps zu laden. Lokale Apps lassen sich ohne Anmeldung verwalten.',
 'Unter „Apps“ installierst du Apps. Mit „Gruppen“ startest du mehrere auf einmal.',

 ],
 fr: [
 'Vos apps Back réunies.', 'Installez, mettez à jour et lancez {n} apps Mac au même endroit.', 'Télécharger pour Mac', 'Guide', 'Explorer les apps', 'Fermer',
 'Ouvrez le fichier DMG et faites glisser Backstage dans Applications.',
 'Pour télécharger les apps, installez GitHub CLI et exécutez gh auth login dans Terminal. La gestion des apps locales ne nécessite pas de connexion.',
 'Installez les apps dans « Apps ». Utilisez « Groupes » pour en lancer plusieurs à la fois.',

 ],
 es: [
 'Tus apps Back, juntas.', 'Instala, actualiza y abre {n} apps de Mac desde un solo lugar.', 'Descargar para Mac', 'Guía rápida', 'Explorar apps', 'Cerrar',
 'Abre el DMG y arrastra Backstage a Aplicaciones.',
 'Para descargar cada app, instala GitHub CLI y ejecuta gh auth login en Terminal. Puedes gestionar las apps locales sin iniciar sesión.',
 'Instala apps en «Apps» y abre varias a la vez desde «Grupos».',

 ],
 ru: [
 'Все приложения Back вместе.', 'Устанавливайте, обновляйте и запускайте {n} приложений для Mac в одном месте.', 'Скачать для Mac', 'Инструкция', 'Все приложения', 'Закрыть',
 'Откройте DMG и перетащите Backstage в папку «Программы».',
 'Для загрузки приложений установите GitHub CLI и выполните gh auth login в Терминале. Локальными приложениями можно управлять без входа.',
 'Устанавливайте приложения на вкладке «Приложения» и запускайте их группами на вкладке «Группы».',

 ]
}
const labels = {
 en:['Home','Apps','Explore apps','Install','Connect GitHub','Launch'],
 ko:['홈','앱','앱 둘러보기','설치','GitHub 연결','실행'],
 ja:['ホーム','アプリ','アプリを見る','インストール','GitHub に接続','起動'],
 'zh-Hans':['首页','应用','探索应用','安装','连接 GitHub','启动'],
 'zh-Hant':['首頁','App','探索 App','安裝','連接 GitHub','啟動'],
 de:['Start','Apps','Apps entdecken','Installieren','GitHub verbinden','Starten'],
 fr:['Accueil','Apps','Explorer les apps','Installer','Connecter GitHub','Lancer'],
 es:['Inicio','Apps','Explorar apps','Instalar','Conectar GitHub','Abrir'],
 ru:['Главная','Приложения','Все приложения','Установка','Вход в GitHub','Запуск']
}
const $ = selector => document.querySelector(selector)
const picker = $('select')
const modal = $('dialog')
const preferred = navigator.languages.map(tag => {
 if (/^zh/i.test(tag)) return /Hant|TW|HK|MO/i.test(tag) ? 'zh-Hant' : 'zh-Hans'
 return tag.split('-')[0]
})
const requested = new URLSearchParams(location.search).get('lang')
let saved
try { saved = localStorage.getItem('language') } catch {}
picker.value = [requested,saved,...preferred].find(key=>Object.hasOwn(copy,key)) || 'en'

function iconButton(name,description) {
 const button = document.createElement('button')
 const image = new Image()
 image.alt = ''
 image.src = 'icons/'+name+'.webp'
 image.onerror = () => { image.onerror=null; image.src='icons/Backstage.webp' }
 button.append(image,name)
 button.onclick = () => {
  $('#title').textContent = name
  $('#details').textContent = description
  $('dialog img').src = image.src
  modal.showModal()
 }
 return button
}
const searchLabels = {
 en:'Search apps', ko:'앱 검색', ja:'アプリを検索', 'zh-Hans':'搜索应用', 'zh-Hant':'搜尋 App',
 de:'Apps suchen', fr:'Rechercher une app', es:'Buscar apps', ru:'Поиск приложений'
}

function render({version,apps},descriptions) {
 const lang = picker.value
 const [heading,summary,download,guide,,close,...steps] = copy[lang]
 const [home,category,explore,...titles] = labels[lang]
 document.documentElement.lang = lang
 document.title = 'Backstage — '+heading
 $('meta[name=description]').content = $('#summary').textContent = summary.replace('{n}',apps.length)
 $('header nav').querySelectorAll('a').forEach((link,i)=>link.textContent=[home,category,guide][i])
 $('#hero h2').textContent=heading
 $('.download span').textContent=download
 const releases = 'https://github.com/stormixus/Backstage/releases/'
 $('.download').href=releases+'download/v'+version+'/Backstage-'+version+'-arm64.dmg'
 $('#version').href=releases+'tag/v'+version
 $('#version').textContent='v'+version
 $('#explore').textContent=explore
 $('#apps h3').textContent='01 / '+category
 $('#start h3').textContent='02 / '+guide
 $('#apps h2').textContent=apps.length+' '+category
 $('form button').ariaLabel=close
 const search = $('#search')
 search.hidden = apps.length <= 12
 search.placeholder = searchLabels[lang]
 search.setAttribute('aria-label',searchLabels[lang])
 search.oninput = () => {
  const query = search.value.trim().toLocaleLowerCase(lang)
  let count = 0
  Array.from($('#dock').children).forEach((button,i) => {
   const name = apps[i]
   const entry = descriptions[name] || {}
   const haystack = [name,entry[lang],entry.en,entry.ko].join(' ').toLocaleLowerCase(lang)
   button.hidden = !haystack.includes(query)
   if (!button.hidden) count++
  })
  $('#apps h2').textContent = count+' '+category
 }
 $('#dock').replaceChildren()
 $('#orbit').replaceChildren()
 apps.forEach((name,i)=>{
  const entry=descriptions[name] || {}
  const button=iconButton(name,entry[lang] || entry.en || entry.ko || name)
  $('#dock').append(button)
  const slot = i - Math.max(0, apps.length - 12)
  if(slot>=0){
   const floating=button.cloneNode(true)
   floating.tabIndex=-1
   floating.onclick=button.onclick
   const row=slot%6
   const side=slot<6?'left':'right'
   floating.style[side]=[21,10,4,5,11,22][row]+'%'
   floating.style.top=[9,23,42,62,79,91][row]+'%'
   floating.style.setProperty('--angle',((i*17)%29-14)+'deg')
   floating.style.animationDelay=-i*1.3+'s'
   $('#orbit').append(floating)
  }
 })
 search.oninput()
 $('ol').replaceChildren(...steps.map((text,i)=>{
  const item=document.createElement('li')
  const title=document.createElement('strong')
  title.textContent=titles[i]
  item.append(title)
  text.split(/(GitHub CLI|gh auth login)/).forEach(part=>{
   if(part==='GitHub CLI'){
    const link=document.createElement('a')
    link.href='https://cli.github.com/'
    link.textContent=part
    item.append(link)
   }else if(part==='gh auth login'){
    const cmd=document.createElement('code')
    cmd.textContent=part
    item.append(cmd)
   }else item.append(part)
  })
  return item
 }))
}
Promise.all(['catalog','descriptions'].map(key=>fetch(key+'.json').then(r=>r.json()))).then(data=>{
 render(...data)
 picker.onchange=()=>{
  try { localStorage.setItem('language',picker.value) } catch {}
  history.replaceState(null,'','?lang='+picker.value+location.hash)
  render(...data)
 }
})
modal.onclick=e=>{if(e.target===modal)modal.close()}
