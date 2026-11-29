# Архитектура CLUTCH: Esports Manager

## Размещение в Roblox

| Папка в репозитории | Место в Roblox | Тип |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | ModuleScript (общие для сервера и клиента) |
| `src/server` | `ServerScriptService.Server` | `Main.server.lua` → Script, остальное ModuleScript |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | `App.client.lua` → LocalScript, остальное ModuleScript |

`Players.CharacterAutoLoads = false` — персонажи не нужны, игра целиком в GUI.
Обмен клиента с сервером — одна `RemoteFunction` `ReplicatedStorage.Remotes.Api`:
`Api:InvokeServer(action, args)` → `{ ok = true, data = ... }` или `{ ok = false, err = "..." }`.

## Модули

### Общие (`src/shared`)
- **Config** — константы: регионы, страны, языки, навыки, позиции и слоты, оружие и
  экономика, тактика и быстрые указания, роли персонала, объекты базы, тренировки.
- **Util** — ГСЧ `newRng(seed)` (Park–Miller), математика, работа с таблицами, форматирование денег.
- **Calendar** — день 0 = 1 января 2026; даты, дни недели, начало сезона (1 янв / 1 июл).
- **Maps** — 7 оригинальных карт. Каждая — ASCII-сетка 50×50 (клетка = 2 единицы):
  `#` стена, `.` улица, `,` помещение, `a`/`b` пол плентов, `t`/`c` спавны, `=` мост, `^` лестница,
  `r` рельсы, `~` вода, `L` расплав, `x` ящик, `o` колонна (последние четыре и `#` непроходимы).
  Узлы навигации `nodes` (в единицах, область w×h для выбора точки на полу), L-рёбра `edges`,
  позиции защиты `def`, поправка баланса `tBias`. `onFloor`/`lineOfSight`/`zoneAt` работают по
  сетке, пути — Дейкстра по узлам. Обязательные узлы: TS, CTS, A, B, AApp, BApp, MidT, MidCT.
- **MatchEngine** — розыгрыш раунда (шаг 0.5 с): закупка, планы атаки/защиты, движение,
  дуэли, бомба, экономика, статистика, рейтинг игрока. `newMatch`, `playRound`,
  `simulateRest`, `takeTimeout`, `playerStats`.
- **QuickSim** — быстрый счёт карты для матчей ИИ против ИИ; шансы на раунд/карту/серию
  (`roundProb`, `mapWinProb` с текущего счёта, `seriesWinProb`).

### Сервер (`src/server`)
- **Main.server** — обработчики `handlers.*`, DataStore (слоты, профиль), глобальный рейтинг,
  автосохранение, фильтр текста.
- **Gen** — генерация мира/игроков/персонала, расчёты (умение, звёзды, зарплаты, стоимость,
  сила команды), автотактика `ensureMapTactics`.
- **Career** — ход дня (`advanceDay`, `continue`), тренировки, сыгранность, финансы,
  спонсоры, контракты, ИИ-трансферы, старение, академия, скаутинг, база, навыки менеджера.
- **Board** — цели сезона, оценки A–F, доверие, итоги сезона, увольнение, экран владельца.
- **Tournaments** — лиги, кубки, мейджоры, квалификации, регистрация, перелёты/взносы,
  конфликты дат, награды, мировой рейтинг, матчи ИИ.
- **Transfers** — интерес игрока, требования, переговоры, выкупы, отчисление, персонал.
- **LiveMatch** — матч пользователя: вето, старт карты, раунды с указаниями, итог серии;
  `preData` (экран перед матчем), `winProb`/`seriesProb`, `pepOptions`/`pepTalk`
  (напутствие), `overview` (обзор карты), `buildReport` (отчёт + статья).
- **Views** — сборка данных для экранов (только чтение).
- **Squad** — язык команды, форма, мнения игроков, лучшие позиции, проблемы, факторы
  сыгранности, трансферы в процессе, ежедневное влияние мнений на настроение.
- **News** — входящие (`add`, `pending`, `unread`). **Ledger** — годовой журнал. **Names** —
  ники, названия, эмблемы, спонсоры.

Зависимости без циклов: `Main → Career → Board/Tournaments → Gen/News/Ledger`,
`Transfers → Career`, `LiveMatch → Career/Tournaments`, `Views → всё (только чтение)`.

### Клиент (`src/client`)
- **App.client** — каркас: фон, сцена 1280×720 с `UIScale`; шапка (44), вкладки разделов (30),
  рабочая область (600), нижняя полоса с подсказкой и кнопкой действия (46);
  каскадное появление экранов (`App.animateIn`, элементы с именем `NoAnim` пропускаются),
  навигация, меню, настройки, «Продолжить». API: `App.call`, `App.act`, `App.go`,
  `App.back`, `App.reload`, `App.refreshHeader`, `App.setChrome`, `App.startCareer`, `App.toMenu`.
- **UI** — компоненты: панели, текст, кнопки, звёзды, таблицы, выпадающие списки,
  модальные окна, `confirm`, `alert`, `toast`, поля ввода. Тема и эффекты: палитра `UI.C`
  (с акцентами `accent`, `accent2`, `lime`), `UI.tween`, `UI.gradient`, `UI.hoverFx` (наведение и
  нажатие — у всех `UI.button` и кликабельных строк таблиц), `UI.shine` (блик), `UI.slideIn`
  (появление), `UI.blob` (пятно света), `UI.upper` (верхний регистр с кириллицей).
- **Art** — флаги, эмблемы, лица (`avatar(params|seed)`), футболки, логотипы, значки.
- **MapRender** — отрисовка сетки карты: клетки склеиваются в прямоугольники; пол, вода,
  тени, грани и кромки стен, ящики, настилы, рельсы, буквы плентов, подписи зон.
- **QuickProfile** — всплывающий быстрый профиль игрока.
- **Screens/** — Start (меню, слоты, выбор команды, создание организации и менеджера),
  Home, Board, Squad, Player, Negotiation, Tactics, Practice, Staff, StaffProfile,
  StaffNegotiation, Scouting, Finances, Org, Facilities, Tournaments, Rankings, PreMatch,
  Match, MatchReport.

## Модель данных сохранения (`save`)

```
version, seed, day, rngState, nextId, userTeamId
manager   = { name, nation, avatar{skin,hair,hairColor,eyes,nose,mouth,beard,shirt},
              skills{tactical,mental,motivation,discipline,youngsters,judgingAbility,judgingPotential},
              preset, scoreMul, score, trophies, seasons, joinedDay, fired }
teams     = { [tid] = { name, short, emblem, color, country, region, quality, rep, roster[pid],
              staff{role→sid}, balance, ownerMonthly, fans, facilities{id→lvl}, language, mapStats{map→{w,l}},
              tactics{mentality, defense, attack{pace,forceBuy,spread}, igl, igl2, sniper, sniper2,
                      maps{mapId→{def,att,sitePref(A|Mid|B|Balanced), defSpots{slot→node}, attSpots{slot→node},
                                  strats{t[{site,style,weight}], ct[{setup,weight}]}}}},
              cohesion, h2h{tid→{w,l}}, results[{day,pts}], points, rank, recent[], trophies[], sponsors[], academy[], rankHistory[] } }
players   = { [pid] = { nick, country, age, langs{code→0..100}, skills{18}, pot, personality{5},
              iglPref, sniperPref, posR{pos→1..5}, posLike, fam{map→0..100}, mapLike, mood, energy,
              teamId, contract{salary,expiry,status,bonus}, rep, stats{m,k,d,rs,mvp,w}, trophies, history } }
staff     = { [sid] = { nick, country, age, skills{7}, interest, bestRole, role, teamId, contract, rep } }
tours     = { [trid] = { name, short, kind(league|cup|major|qual), tier, region, startDay, endDay,
              status(invite|upcoming|running|finished), teams[], matches[], table{}, placements{},
              invites{tid→pending|accepted|declined}, band{lo,hi}, deadline, qualOf/qualId, prize, ptsMul, bo } }
tourOrder, rankingOrder, inbox[{id,day,title,body,kind,sender,action,mustRespond,read,done,
              attach{type=player,pid | type=prematch,tourId,matchId}}]
board     = { security, offer{regular,high}, goals{…}, prev, history[] }
negotiations{pid→{…, pendingDay, awaiting}}, staffNegs{sid→{patience, offer{role,salary,expiry}, feedback, pendingDay}},
staffShortlist{sid→true}, worldMoves[{day,text,teamId}] (team.moves — последние 10),
practice{intensity, schedule[7][3], maps[], auto, autoPreset, famSnap{map}, abSnap{pid}}, known{pid→0..100}, shortlist, scouting[], negotiations{}, buyouts{}, bids[],
sponsorOffers[], finHistory[], ledger{year→{prize,…}}, userResults[], leagueSeasons{}, majors{},
matchReports[{id,day,tourId,tour,label,bo,oppId,won,score,maps[{map,s,p[2][5]{id,nick,k,a,d,adr,fk,fd,r,n},
              ts[2]{fullBuys,saves,clutches,fk}, ku[5][5], ko[5][5], tl}], before[4], after[4], delta[2], preProb, mvp, title, text}] (последние 6), reportSeq
team.results[{day,pts,src?}] — места в турнирах и очки за каждый матч (без src)
```

`usedNicks`/`usedTeamNames` не сохраняются и восстанавливаются при загрузке (`rebuildCaches`).

DataStore `ClutchCareer_v1`: `p_<userId>` — профиль (слоты, настройки, лучший счёт),
`u_<userId>_<1..3>` — карьеры. OrderedDataStore `ClutchManagerScore_v1` — лучший счёт.

## Действия API (`handlers` в Main.server.lua)

- **Меню/профиль:** `init`, `profile`, `loadSlot`, `deleteSlot`, `toMenu`, `setSettings`,
  `preview`, `previewTeam`, `newCareer`, `restartCareer`, `save`, `leaderboard`
- **Экраны (чтение):** `header`, `home`, `squad`, `player`, `tactics`, `practice`, `staff`,
  `scouting`, `finances`, `org`, `facilities`, `tournaments`, `tournament`, `rankings`,
  `board`, `negotiation`, `prematchReport` (tourId, matchId)
- **Время и почта:** `continue` (→ `ok|news|match|respond|fired`), `readNews`, `invite`,
  `bid`, `commitGoals`, `sign` (ответ на «готов подписать»: kind player|staff, accept)
- **Тактика/состав:** `setSlot`, `setSitePref`, `setTactic`, `setRole`, `clearRole`,
  `setLanguage`, `setSpot`, `resetSpots`, `addStrat`, `removeStrat`, `copyTactics`,
  `autoTactics`, `swapRoster`, `setPractice` (schedule/preset/auto/intensity/maps)
- **Персонал/скаутинг/трансферы:** `hireStaff`, `fireStaff`, `scout`, `cancelScout`,
  `shortlist`, `scoutStaff`, `staffProfile`, `staffShortlist`, `staffNegotiation`,
  `staffNegStart`, `staffNegSuggest`, `staffNegConfirm`, `staffNegWithdraw`, `negStart`, `negSuggest`, `negConfirm`, `negWithdraw`, `buyout`, `release`, `setStatus`
- **Финансы/база:** `sponsorAccept`, `sponsorDecline`, `upgrade`, `downgrade`,
  `academyPromote`, `academyRelease`
- **Матч:** `matchStart` (с `pre` = `LiveMatch.preData`), `matchPre`, `veto`, `mapStart`, `round`,
  `timeout`, `simMap`, `pepTalk` (без аргументов — варианты, `option` — сказать), `matchOverview`,
  `matchFinish` (→ `summary.reportId`), `matchReport` (id; без id — последний)

## Ход одного дня (`Career.advanceDay`)

1. `day += 1`; тренировки команды пользователя, контракты, скаутинг.
2. Понедельник — трансферы ИИ; истёкшие ставки закрываются.
3. 1 января — старение и новые таланты; 1 марта — набор в академию.
4. 1-е число — рост ИИ, финансы, предложения спонсоров, ставки ИИ, рост навыков менеджера.
5. `Tournaments.daily`: новые лиги в начале сезона, объявление кубков за 16 дней,
   финализация участников в дедлайн, старт турниров, матчи ИИ, прогресс сеток, рейтинг по понедельникам.
6. Бонусы спонсоров; отчёты перед матчами (`Career.prematchReports`, за день до матча); 1-е число — `Board.seasonEnd` (1 янв/1 июл), `Board.monthly`, `checkFired`.

`Career.continue` крутит до 7 дней и останавливается на матче, письме «Требует ответа»
или важной новости.

## Матч пользователя

`matchStart` создаёт сессию `LiveMatch` (в памяти, не в сохранении) → вето → `mapStart`
(движок, стороны) → напутствие (`live.pep`: pre → half после 12-го раунда → timeout) →
`round` (кадры + события + табло) повторяется → по завершении карты `between`/`done` →
`matchFinish` записывает результат в турнир (очки за матч), статистику, отчёт о матче и
письма. На клиенте открытые окна напутствия/обзора ставят воспроизведение на паузу
(`blockers` в `Screens/Match.lua`).
При выходе игрока незавершённый матч досимулируется (`LiveMatch.finalize`).

## Тесты (`tests/`)

| Файл | Что делает |
|---|---|
| `harness.py` | Запускает Lua 5.1 (lupa), подменяет `require`/`script`/`game` |
| `roblox_mock.lua` | Эмуляция Instance, UDim2, Color3, событий, сервисов, DataStore, task; поиск и клики по UI |
| `syntax_check.py` | Компиляция всех файлов |
| `globals_check.py` | Поиск необъявленных глобальных переменных |
| `test_engine.lua`, `test_balance.lua` | Движок, баланс T/CT |
| `test_maps.lua` | Карты: обязательные узлы, достижимость, входы на пленты, пути по полу |
| `test_maps_render.lua` | Предпросмотр всех карт в PNG (через `render_harness.py`) |
| `test_career.lua` | 400 дней карьеры с матчами через движок |
| `test_serialize.lua` | Правила DataStore/RemoteFunction, размер сохранения |
| `test_client.lua` | Смоук-тест: реальные Main и App, прокликивание всех экранов |
| `render_harness.py` + `test_screens.lua` | PNG-скриншоты экранов |
| `run_all.sh` | Всё вместе |
