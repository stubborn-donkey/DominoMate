# 모바일 웹은 HTML 입력 칸으로 한글 자판·선택·붙여넣기를 지원한다.
# JS에서 직접 게임을 재진입하지 않고 다음 프레임에 처리한다.
extends RefCounted

var pending: JavaScriptObject
var accept: Callable

func open(caption: String, value: String, limit: int, done: Callable, copy := false) -> void:
	close()
	accept = done
	var options := {caption=caption, value=value, limit=limit, copy=copy,
		ok=tr("확인"), cancel=tr("취소"), paste=tr("붙여넣기"),
		manual=tr("선택된 코드를 길게 눌러 복사"), hold=tr("입력 칸을 길게 눌러 붙여넣기")}
	JavaScriptBridge.eval(OPEN + "(" + JSON.stringify(options) + ")", true)
	pending = JavaScriptBridge.get_interface("dominoArenaField")

func poll() -> void:
	if pending == null or not pending.ready: return
	var done := accept
	var answer = pending.answer
	close()
	if answer is String and done.is_valid(): done.call(answer)

func close() -> void:
	if pending != null: pending.dismiss()
	pending = null
	accept = Callable()

const OPEN := """
(function(o){
 const state = window.dominoArenaField = {ready:false,answer:null};
 let dialog;
 state.dismiss = () => {
   if(dialog) dialog.remove();
   if(window.dominoArenaField === state) delete window.dominoArenaField;
   document.querySelector("canvas")?.focus();
 };
 function finish(value){
   if(state.ready) return;
   state.answer=value;
   state.ready=true;
 }
 function form(manual){
   dialog=document.createElement("dialog");
   dialog.style.cssText="position:fixed;top:max(8px,env(safe-area-inset-top));bottom:auto;margin:0 auto;box-sizing:border-box;width:min(90vw,410px);max-height:94dvh;overflow:auto;padding:12px;background:#201923;color:#fff2ce;border:3px solid #a86d42;box-shadow:0 0 0 3px #1d111b,0 0 0 100vmax #100913b0;font:bold 16px sans-serif;text-align:center";
   function add(tag,text,style){
     const node=document.createElement(tag);
     node.textContent=text;
     node.style.cssText=style;
     dialog.appendChild(node);
     return node;
   }
   const label=add("label",manual?o.manual:o.caption,"display:block;color:#ffde91");
   const field=add(manual||o.limit>32?"textarea":"input","","display:block;box-sizing:border-box;width:100%;height:"+(manual||o.limit>32?58:38)+"px;margin:9px 0;background:#121622;color:#ffefd0;border:2px solid #438a7b;padding:6px;font:16px monospace;user-select:text;-webkit-user-select:text;resize:none");
   field.id=label.htmlFor="dm-arena-input";
   field.readOnly=manual;
   field.spellcheck=false;
   field.maxLength=o.limit;
   field.value=o.value;
   field.autocomplete="off";
   function button(text,primary,action){
     const b=add("button",text,"height:40px;width:30%;margin:1%;border:0;border-bottom:4px solid #542d28;font:bold 14px sans-serif;touch-action:manipulation;"+(primary?"background:#ffca4c;color:#351824":"background:#27645b;color:#fff6d7"));
     b.onclick=action;
   }
   if(!manual){
     button(o.cancel,false,()=>finish(null));
     button(o.paste,false,async()=>{
       try{field.value=(await navigator.clipboard.readText()).slice(0,o.limit)}
       catch{label.textContent=o.hold; field.focus()}
     });
   }
   const ok=()=>finish(manual?null:field.value);
   button(o.ok,true,ok);
   dialog.oncancel=e=>{e.preventDefault();finish(null)};
   dialog.onkeydown=e=>{
     e.stopPropagation();
     if(e.key==="Enter"&&!e.isComposing&&!e.shiftKey&&e.target===field){e.preventDefault();ok()}
   };
   const parent=document.fullscreenElement||document.body;
   parent.appendChild(dialog);
   if(dialog.showModal) dialog.showModal(); else dialog.setAttribute("open","");
   field.focus();
   if(manual || o.value) field.select();
 }
 if(!o.copy) form(false);
 else {
   const fallback=()=>{if(window.dominoArenaField===state) form(true)};
   try{navigator.clipboard.writeText(o.value).then(()=>finish("copied"),fallback)}
   catch{fallback()}
 }
})
"""
