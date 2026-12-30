// 게임 주인 권한 검사: 주인만 신고를 보고, 남의 순위·맵·보관 기록을 지울 수 있는지. 모의 서버만 씀 (켜는 법은 tests/rank_test.gd 맨 위)
//  node tests/owner_rules_test.mjs
const D = 'projects/demo-rank/databases/(default)/documents', B = 'http://127.0.0.1:8085/v1/' + D;
const OWNER = 'DKdKuwLWHcWioXlbFcy0kWV0BWI3', b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
const token = uid => `${b64({alg: 'none'})}.${b64({sub: uid, user_id: uid, aud: 'demo-rank', iss: 'https://securetoken.google.com/demo-rank', iat: 1, exp: 9999999999, firebase: {sign_in_provider: 'google.com'}})}.`;
const ask = async (as, method, path, fields) => (await fetch(`${B}/${path}`, {method, headers: {'Content-Type': 'application/json', ...(as && {Authorization: 'Bearer ' + (as === 'root' ? 'owner' : token(as))})}, body: fields && JSON.stringify({fields})})).status;
const int = n => ({integerValue: String(n)}), str = s => ({stringValue: s});
let bad = 0;
const check = (got, want, what) => { if (got !== want) { bad++; console.error('실패:', what, got); } };
const all = ['ranks/kim', 'saves/kim', 'weekly/0/ranks/kim', 'weekly/0/plays/kim', 'maps/m1', 'reports/user-kim_lee'];
for (const p of all) check(await ask('root', 'PATCH', p, {uid: str('kim'), flags: int(3), clears: int(2), map: str('user-kim')}), 200, '준비 ' + p);
for (const who of [null, 'lee']) {
  check(await ask(who, 'GET', 'reports?pageSize=10'), 403, '남이 신고 목록 보기');
  for (const p of all) check(await ask(who, 'DELETE', p), 403, `${who} 가 지우기 ${p}`);
  check(await ask(who, 'PATCH', 'maps/m1?updateMask.fieldPaths=flags', {flags: int(0)}), 403, '남이 신고 수 돌리기');
}
check(await ask(OWNER, 'GET', 'reports?pageSize=10'), 200, '주인이 신고 목록 보기');
check(await ask(OWNER, 'GET', 'saves/kim'), 403, '주인도 남의 진행 기록은 못 읽음');
check(await ask(OWNER, 'PATCH', 'maps/m1?updateMask.fieldPaths=clears', {clears: int(99)}), 403, '주인도 성공 수는 못 바꿈');
check(await ask(OWNER, 'PATCH', 'maps/m1?updateMask.fieldPaths=flags', {flags: int(0)}), 200, '주인이 신고 수 돌리기');
for (const p of all) check(await ask(OWNER, 'DELETE', p), 200, '주인이 지우기 ' + p);
console.log(`주인 권한 검사: 문제 ${bad}개`);
process.exit(bad ? 1 : 0);
