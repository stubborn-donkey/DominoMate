# 효과음·배경음악 출처

사용자가 올린 무료 소리(Pixabay)를 잘라서 크기를 맞추고 ogg로 바꿔 씀.
Pixabay 콘텐츠 라이선스: 상업용 무료, 출처 표기 의무 없음(그래도 기록해 둠). 소리만 따로 되파는 것은 금지.
원본 mp3: 프로젝트 파일 sound/original/

| 게임 파일 | 원본 (제작자 - 제목, Pixabay 번호) | 자른 구간 |
|---|---|---|
| domino_1~5.ogg | freesound_community - Domino Pieces 2 (103468) | 0.68 / 1.535 / 2.69 / 3.395 / 8.365s부터 각 0.22s |
| place.ogg | freesound_community - trung gach a (96162) | 0.07s부터 0.36s |
| enemy_hit.ogg | Universfield - Impact Thud (291047) | 0.08s부터 0.45s |
| enemy_crack.ogg | floraphonic - Bone Break 3 (218510) | 전체 0.43s |
| break_pawn.ogg | lordsonny - Small Rock Break (194553) | 0.03s부터 1.2s |
| break_bishop.ogg | Universfield - Broken Glass Impact (454859) | 0.03s부터 1.10s |
| break_knight.ogg | Dragon Studio - Car Crash Sound (376882) | 0.03s부터 0.70s |
| break_rook.ogg | Universfield - Glass Bottle Smash (277554) | 0.03s부터 1.00s |
| break_boss.ogg | Universfield - Heavy Body Fall (352446) | 0.30s부터 1.50s |
| box_thud.ogg | Universfield - Ground Impact (352053) | 0.15s부터 0.90s |
| fire.ogg | Dragon Studio - Crackling Fire (584730) | 2.0s부터 1.30s |
| elec.ogg | Dragon Studio - Elemental Spell Impact Electric (448567) | 3.02s부터 1.0s |
| water.ogg | DavidDumaisAudio - Large Underwater Explosion (190270) | 0.40s부터 1.6s |
| fanfare.ogg | Universfield - Level Up Fanfare (151765) | 0.05s부터 2.6s |
| ting.ogg | u_vfd6lcdzng - Ting Sound (197759) | 0.08s부터 1.4s |
| get_item.ogg | freesound_gamestudio - Get Item (394523) | 0.02s부터 1.4s |
| click.ogg | freesoundeffects - Button Click (289742) | 0s부터 0.15s |
| knock.ogg | u_scysdwddsp - Wood Effect (254997) | 0.72s부터 0.30s |
| switch.ogg | Dragon Studio - Button Press 3 (386171) | 0.59s부터 0.38s |
| door.ogg | Dragon Studio - Heavy Door Unlocking (515258) | 0.05s부터 1.4s |
| roll.ogg | Dragon Studio - Heavy Rock Rolling (515254) | 0.08s부터 1.4s |
| creak.ogg | Dragon Studio - Boat Creaking (636724) | 0s부터 1.1s |
| fail.ogg | Universfield - Fail Trumpet (144746) | 0s부터 1.6s |
| coin.ogg | driken5482 - Retro Coin 4 (236671) | 0s부터 0.18s |
| bgm_game.ogg | freesound_community - Monk Chant Fantasy (23137) | 전체 94s, 반복 |

안 쓰는 원본: Universfield - Fast Body Fall Impact (352725), Heavy Object Falling (291096) — 도미노·폰 소리를 더 맞는 걸로 바꿈.
효과음은 모노 44.1kHz, 크기 -16 LUFS(짧은 건 최고점 -3dB), 배경음악은 스테레오 -18 LUFS.

## 도미노 조작 효과음

| 게임 파일 | Pixabay 원본 | 편집 |
|---|---|---|
| turn.ogg | Chisper · [UI Click Wooden](https://pixabay.com/sound-effects/film-special-effects-ui-click-wooden-634791/) | 첫 0.12초, 회전 방향에 따라 음높이 변경 |
| recall.ogg | Chisper · UI Click Wooden + freesound_community · trung gach a (96162) | 첫 0.13초를 1.29배로 재생하고 33ms 뒤 배치음을 1.42배로 합성 |
| retry.ogg | PebblesPengu1 · [Clack](https://pixabay.com/sound-effects/film-special-effects-clack-334399/) | 0.47초부터 0.21초, 133ms 간격으로 두 번째 음을 낮춰 합성 |
| hint.ogg | u_scysdwddsp · Wood Effect (254997) + u_vfd6lcdzng · Ting Sound (197759) | 기존 knock과 ting을 67ms 간격으로 합성 |

[Pixabay 콘텐츠 라이선스](https://pixabay.com/service/license-summary/) 적용. 새 원본 두 개는 시안 제작용으로만 사용하고 게임에는 편집된 Ogg 파일을 넣었다.

## 도전 결과 효과음

| 게임 파일 | Pixabay 원본 | 편집 |
|---|---|---|
| heart_break.ogg | floraphonic · Bone Break 3 (218510) | 기존 enemy_crack의 첫 0.32초를 1.12배로 재생 |
| heart_heal.ogg | u_vfd6lcdzng · Ting Sound (197759) | 기존 ting의 0.03초부터 0.38초와 0.49초를 각각 0.92배, 1.23배로 재생해 67ms 간격으로 합성 |
| shield.ogg | SectionSound · [Shield Block Shortsword](https://pixabay.com/sound-effects/film-special-effects-shield-block-shortsword-143940/) | 첫 0.36초를 0.89배로 재생 |

[Pixabay 콘텐츠 라이선스](https://pixabay.com/service/license-summary/) 적용. 게임에는 B안의 편집된 효과음을 사용한다.

## 스킨 장착음

skin_{none,fire,water,elec}_{0,1,2}.ogg는 각 속성의 기본·중간·최고 단계별 편집본이다. [Pixabay 콘텐츠 라이선스](https://pixabay.com/service/license-summary/) 음원을 편집하고 기포와 전기 방전 질감을 직접 합성했다.

- 공통 타격과 장식음은 앞서 기록한 UI Click Wooden, Clack, Ting Sound와 KoiRoylers의 [Gear Click](https://pixabay.com/sound-effects/film-special-effects-gear-click-351962/)을 사용했다.
- 무속성은 photos_의 [Metal Clink](https://pixabay.com/sound-effects/film-special-effects-metal-clink-415813/), 불은 Crackling Fire와 Universfield의 [Magic Twinkle](https://pixabay.com/sound-effects/film-special-effects-magic-twinkle-244951/)을 사용했다.
- 물은 freesound_community의 [Water Drip](https://pixabay.com/sound-effects/film-special-effects-water-drip-45622/), Universfield의 [Water Drop](https://pixabay.com/sound-effects/nature-water-drop-131023/), Large Underwater Explosion을 사용했다.
- 전기는 Elemental Spell Impact Electric과 합성된 스파크를 사용했다.

## 보드 환경음과 조작 효과

아래 파일은 모두 24 kHz 모노 Ogg Vorbis다. 세 테마는 기존 음원과 합성음을 섞었다. 왕궁과 나머지 효과음 네 개는 직접 합성했다.

- `room_pond.ogg`는 위에 기재한 Water Drip, Water Drop, Large Underwater Explosion을 잘라 속도와 대역을 바꾸고 잔물결을 합성했다. 24초 반복.
- `room_elec.ogg`는 Heavy Rock Rolling 저역과 Elemental Spell Impact Electric의 짧은 방전에 회전음을 합성했다. 24초 반복.
- `room_lava.ogg`는 Crackling Fire와 Large Underwater Explosion의 저역, 합성 기포를 겹쳤다. 24초 반복.
- `room_mix.ogg`는 왕궁의 바람과 종소리를 담은 18초 반복음이다.
- `guide_light.ogg`는 튜토리얼 시작과 배치 완성, `blocked.ogg`는 배치와 밀기가 불가능할 때 쓰는 두 음이다.
- `chain_beat.ogg`는 네 번째 착지마다 더하는 타격음이다. `royal_hit.ogg`는 퀸과 킹의 등장과 파괴에 더하는 울림이다.

## 보스 처치와 왕관 착지

- `boss_impact.ogg`는 음높이가 빠르게 낮아지는 북 세 겹과 대역별 잡음, 저음의 배음을 합성한 1.65초 타격음이다.
- `crown_resolve.ogg`는 A와 E를 중심으로 쌓은 금관악기풍 화음과 북에 좌우 반사음과 잔향을 더한 2.85초 효과음이다.
- 두 파일은 외부 음원 없이 직접 합성한 32 kHz 스테레오 Ogg Vorbis다.

## 왕궁 테마 음악 및 메뉴 효과음

- Sound로 생성한 오리지널 연주곡 8곡을 편집해 반복 재생한다. 파일은 bgm_menu, bgm_tutorial, bgm_normal, bgm_pond, bgm_elec, bgm_lava, bgm_mix, bgm_weekly이다.
- 메뉴와 지역 진입 영상 5편은 B안의 관현악을 유지한다. 게임판에는 A안 7곡을 메뉴보다 3dB 낮게 재생한다. 영상에는 기존 환경음과 충격음도 섞었다.
- ring_tick은 knock, place, stage_thud를 편집했다. menu_wave는 domino_1~4, knock, stage_thud, place를 혼합했다.
