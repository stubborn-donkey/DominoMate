extends RefCounted

# 15점 원본. 메뉴와 보상 카드는 같은 그림을 정수 배율로 표시한다.
const COLORS := {
	"O":"1b1320","W":"fff8cd","Y":"ffcf55","G":"e19233","B":"884535",
	"R":"fa4931","D":"a31e31","F":"ff882d","P":"ff9b99","H":"ff4268",
	"T":"5af5bc","M":"16ae8c","S":"186866","L":"c6fff6","A":"5bcaff",
	"C":"3475cc","V":"704eb5","I":"cb9bff","K":"462967","U":"71404a"
}
const ART := {
	"crown":[
		".......O.......","......OWO......",".O....OYO....O.","OWO..OGYGO..OWO",
		"OYO..OYYYO..OYO","OGYOOYWWWYOOYGO","OGYYYGYRYGYYYGO",".OYGYGRPRGYGYO.",
		".OGGYYGRGYYGGO.",".OYYYYYYYYYYYO.","..OBBBBBBBBBO..","..OWYYWWYYWYO..",
		"..OGGGGGGGGGO..","...OOOOOOOOO...","..............."],
	"pearl":[
		".......O.......","......OLO......",".....OLAO......","....OLAACO.....",
		"...OLAWWLCO....","..OALWWLLACO...",".OCAWLLAAACCO..",".OCAAAAAAACCO..",
		"OYOCCAACCCVCOYO","OGYOCCCVVVOOYGO",".OGYOOOOOOOYGO.","..OGYYYLYYYGO..",
		"...OBGYTYGBO...",".....OGYGO.....","......OOO......"],
	"shield":[
		"......OOO......","....OOYWYOO....","..OOYYWWYYYOO..","OWYYGGOYOGGYYYO",
		"OYGOCCOWOCCOGYO","OYOCACOWOCACOGO","OGOCWWWWWWWCOGO","OGOCACOWOCACOGO",
		".OGOCCOWOCCOGO.",".OGOCCOWOCCOGO.","..OGOCCWCCOGO..","...OGOOCOOGO...",
		"....OGYYYGO....",".....OOGOO.....",".......O......."],
	"feather":[
		"..........OOO..","........OOYWO..","......OOFYWWO..",".....OFRYYWGO..",
		"....OFRFYWGO...","...OFRFYWOO....","...ORFYWGOOO...","..ORFYWGYGO....",
		"..ODFYGGOO.....","..ODYYGO.......","...OYOO........","..OGO..........",
		".OGO...........","OGO............","OO............."],
	"scepter":[
		".........OOO...","........OIIIO..",".......OIWIVVO.","......OILIVVKO.",
		".....OYIVVVKOYO",".....OGOVVKOYO.",".....OGYOOGYO..","......OGYYGO...",
		".....OYOGO.....","....OYGO.......","...OYGO........","..OYGO.........",
		".OYGO..........","OIGO...........",".OO............"],
	"gear":[
		".....OOOOO.....","..OO.OWYYO.OO..",".OWYOOYYGOOYGO.",".OYYGGGGGGGYGO.",
		"..OGYOOYOOYGO..","OOOGYOOOOOYGOOO","OWYGOOTLTOOGYYO","OYYGYOLWMOYGYGO",
		"OYBGOOTMTOOGGBO","OOOGYOOOOOYGOOO","..OGGYOOOYBGO..",".OGYYGGGGGYGBO.",
		".OYGOOYGBOOGGO.","..OO.OGGBO.OO..",".....OOOOO....."],
	"hourglass":[
		".OOOOOOOOOOOOO.",".OWWYYYYYYYYGO.",".OGGGGGGGGGGBO.","..OGLAAAAALGO..",
		"..OGOLCCCLOGO..","..OGOYYYYYOGO..","..OGOOGYGOOGO..","..OGO.OYO.OGO..",
		"..OGOOLYLOOGO..","..OGOLAYALOGO..","..OGLAAYAALGO..","..OGLAYYYALGO..",
		".OWWYYYYYYYYGO.",".OGGGGGGGGGGBO.",".OOOOOOOOOOOOO."],
	"bounty":[
		".....OOOOO.....","...OOWWYYGOO...","..OWYYYYYYGGO..",".OWYGGGGGGGYBO.",
		".OYYGBYYYBGYBO.","OWYGBGWYWGBGYBO","OYYBGGWYWGGBYBO","OYYBGWWWWWGBYBO",
		"OYYBGGWYWGGBYBO","OGYGBGWYWGBGYBO",".OGYGBYYYBGYBO.",".OBYGGGGGGGYBO.",
		"..OBYYYYYYYBO..","...OOBBBBBOO...",".....OOOOO....."],
	"book":[
		"...OOOOOOOOOO..","..OYYYGGGGGGOO.",".OYWWWWWWWWYBO.","OYYYYYYYYYYGBO.",
		"OYMSSSSSSSYGBO.","OYSMLMLMMSYGBO.","OYSMMLMMMSYBOO.","OYSLLWLLMSYBYO.",
		"OYSMMLMMMSYBOO.","OYSMLMLMMSYGBO.","OYMSSSSSSSYGBO.","OYYYYYYYYYYGBO.",
		"OBBBBBBBBBBBOO.","OOOOOOOHHOOOO..",".......HO......"],
	"twin":[
		"..OOOOOO.......",".OAALLLCO......",".OLLLLACO......",".OLCCLACO......",
		".OLCCLAOOOOOOO.",".OLLLLOYWWWYGO.",".OAAAAOWWWWYGO.",".OLLLLOWGGWYGO.",
		".OLCCLOWGGWYGO.",".OLCCLOWWWWYGO.",".OLLLLOYYYYYGO.",".OACCCOWWWWYGO.",
		"..OOOOOWGGWYGO.","......OWWWWYGO.",".......OOOOOO.."],

	"fire":[
		".......O.......","......OFO......","......OYFO.....","....OOOWYRO....",
		"...OFOFWYRO.O..","..OFYFYYFFOORO.",".ORYWYFFYYFFRO.",".OFYRRFFRRRYFO.",
		".OFRPPDRPPRRFO.",".ORPWPHPPHHRRO.","..ODPHHHHHRDO..","...ODHHHHRDO...",
		"....ODHHRDO....",".....ODRDO.....","......ODO......"],
	"shock":[
		".........OOOOO.","........OWYYGO.",".......OWYYGO..","...OO.OWYYGO...",
		"..OAOOWYYGO.O..",".OACOWYYOOOOAO.",".OCOWWWYYYYGOO.","..OOOOGYYYGOAO.",
		".OACOOGYYGOOAO.",".OACOGYYGOOACO.","..OCOYYGOOACO..","...OWYGOOCCO...",
		"..OWYGO.OOO....",".OWGO..........",".OO............"],
	"lucky":[
		".....OOOOO.....","...OOWWYYYOO...","..OWYYGGGGYGO..",".OWYGLLLLLGYGO.",
		".OYGLLMMMTLGGO.","OWYLMMLMLMMLYBO","OYYLMTTMTTMLYBO","OYGSMTLLLTMSYBO",
		"OYGSMMTLTMMSYBO","OGYSMMTMTMMSYBO",".OGYSMMTMMGYBO.",".OBGYSSTMYYGBO.",
		"..OBGYYYYYGBO..","...OOBBBBBOO...",".....OOOOO....."],
	"recycle":[
		".......O.......","......OTO......",".....OLTTO.....","....OLTTTMO....",
		".....OOTO......",".OOOOOOTOOOOOO.","OWYYGGOTOGYYWYO",
		"OGBBBBOTOBBBBGO","OYYYYYTTTYYYYYO",".OGUUBMMMBUUGO.",".OYUUMSSSMUUGO.",
		".OYUUMTTTMUUGO.",".OGUUBMMMBUUGO.",".OYYYYGGGYYYGO.","..OOOOOOOOOOO.."],
	"vital":[
		"..OOOO...OOOO..",".OWYYGOOOWYYGO.","OWYHHHGWGHHPYGO","OYHPPHHHHHPPHGO",
		"OYHPHHWWWHHHHGO","OGHHHHWWWHHHHGO","OGHHWWWWWWWHHGO",".OGHWWWWWWWHGO.",
		".OGDHHWWWHHDGO.","..OGDHWWWHHGO..","...OGDHHHDGO...","....OGDHDGO....",
		".....OGDGO.....","......OGO......",".......O......."],
	"coin":[
		"...OOO...OOO...","..OIIIOOOIIVO..","...OVVIIVVKO...","....OYYWYGO....",
		"...OOGGGGGOO...","..OIVVVVVVIKO..",".OIVVVYYYVVVKO.","OIVVVYWWWYVVVKO",
		"OIVVYWYGYWYVVKO","OVVVYWWGWWYVVKO","OVKVYGYGYGYVKVO","OVKKVYWWWYVKKVO",
		".OKKKVYYYVKKKO.","..OOVVVVVVVOO..","....OOOOOOO...."]
}

static func texture(key: String, scale: int) -> ImageTexture:
	var img := Image.create(15, 15, false, Image.FORMAT_RGBA8)
	for y in 15:
		var line: String = ART[key][y]
		for x in 15:
			if line[x] != ".":
				img.set_pixel(x, y, Color(COLORS[line[x]]))
	if scale > 1:
		img.resize(15*scale, 15*scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)
