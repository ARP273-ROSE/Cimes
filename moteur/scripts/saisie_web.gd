## Saisie de texte sur tablette et téléphone, dans la page web (retour du 01/01/2027 : « sur la PWA le clavier de l'appareil
## n'apparaît pas pour écrire le nom du joueur »). Un champ dessiné par le moteur n'existe pas pour le navigateur : iPhone et iPad
## n'ouvrent leur clavier que si le doigt touche un VRAI champ de la page. On en montre donc un, par-dessus le jeu, avec OK et ANNULER ;
## le texte revient dans le champ du moteur. Ordinateur : rien ne change.
class_name SaisieWeb
extends RefCounted

const PAGE: String = """(function(valeur,titre,maxi){
var v=document.getElementById('pn_saisie');if(v)v.remove();
var f=document.createElement('form');f.id='pn_saisie';f.autocomplete='off';
f.style.cssText='position:fixed;inset:0;z-index:9998;background:rgba(0,0,0,.65);display:flex;flex-direction:column;gap:14px;align-items:center;justify-content:flex-start;padding:12vh 20px 20px;font:20px -apple-system,Roboto,sans-serif';
var i=document.createElement('input');i.type='text';i.value=valeur;i.placeholder=titre;if(maxi>0)i.maxLength=maxi;
i.setAttribute('autocapitalize','words');i.setAttribute('autocorrect','off');i.spellcheck=false;i.setAttribute('enterkeyhint','done');
i.style.cssText='font-size:24px;padding:14px 16px;width:min(420px,86vw);border-radius:12px;border:2px solid #8fb7ff;background:#fff;color:#111;user-select:text;-webkit-user-select:text';
var l=document.createElement('div');l.style.cssText='display:flex;gap:14px';
var b=function(t,type,fond){var x=document.createElement('button');x.type=type;x.textContent=t;x.style.cssText='font-size:20px;padding:14px 30px;border-radius:12px;border:0;color:#fff;background:'+fond;l.appendChild(x);return x;};
window.__pn_saisie=null;
var fin=function(t){if(!f.parentNode)return;window.__pn_saisie=t===null?'0':'1'+t;i.blur();f.remove();var c=document.querySelector('canvas');if(c)c.focus();};
f.addEventListener('submit',function(e){e.preventDefault();fin(i.value);});
b('ANNULER','button','#5a6478').addEventListener('click',function(){fin(null);});
b('OK','submit','#2f8f4a');
['keydown','keyup','keypress','touchstart','touchmove','touchend','mousedown','mouseup','pointerdown','pointerup'].forEach(function(n){f.addEventListener(n,function(e){e.stopPropagation();});});
f.appendChild(i);f.appendChild(l);document.body.appendChild(f);
i.focus();try{i.setSelectionRange(i.value.length,i.value.length);}catch(e){}
})(%s,%s,%d);"""


## Appareil qui se touche, dans la page web ?
static func utile() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("(navigator.maxTouchPoints||0)>0||'ontouchstart' in window", true))


## Le champ du moteur ouvre celui de la page quand on le touche.
static func brancher(e: LineEdit) -> void:
	if not utile():
		return
	e.virtual_keyboard_enabled = false
	e.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			e.accept_event()
			_saisir(e))


static func _saisir(e: LineEdit) -> void:
	e.release_focus()
	JavaScriptBridge.eval(PAGE % [JSON.stringify(e.text), JSON.stringify(e.placeholder_text), e.max_length], true)
	while is_instance_valid(e) and e.is_inside_tree():
		await e.get_tree().create_timer(0.1).timeout
		var r: Variant = JavaScriptBridge.eval("document.getElementById('pn_saisie')?'':(window.__pn_saisie||'0')", true)
		if r == null or String(r) == "":
			continue
		if String(r).begins_with("1") and is_instance_valid(e):
			e.text = String(r).substr(1).strip_edges()
			if e.max_length > 0:
				e.text = e.text.substr(0, e.max_length)
			e.text_changed.emit(e.text)
			e.text_submitted.emit(e.text)
		return
	# (panneau fermé entre-temps)
	JavaScriptBridge.eval("(function(){var f=document.getElementById('pn_saisie');if(f)f.remove();})()", true)
