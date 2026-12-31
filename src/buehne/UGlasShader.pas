{* UltraStar Deluxe - Karaoke Game
 *
 * Shader der Bühnen-Oberfläche (siehe UGlas.pas).
 * Jede Fläche ist ein Rechteck im Raum. Der Fragment-Shader berechnet die Form selbst (Abstand zum gerundeten Rand),
 * dadurch bleiben Kanten in jeder Auflösung scharf. Alle Farben werden mit vormultipliziertem Alpha ausgegeben.
 *}

unit UGlasShader;

interface

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

const
  LF = #10;

  // smoothstep mit vertauschten Grenzen und pow mit negativer Basis sind in GLSL nicht festgelegt, deshalb eigene Fassungen
  HILFEN =
    'float st(float a,float b,float x){ x=clamp((x-a)/(b-a),0.,1.); return x*x*(3.-2.*x); } float qu(float x){ return x*x; }';

  SH_ECKEN =
    'in vec2 a; uniform mat4 uM; uniform vec2 uG; uniform float uRand;' + LF +
    'out vec2 p; out float wy;' + LF +
    'void main(){ p=(a-.5)*(uG+2.*uRand); vec4 P=uM*vec4(p,0.,1.); wy=P.y; gl_Position=vec4(P.x/960.,-P.y/540.,0.,(2400.-P.z)/2400.); }';

  SH_SCHRIFT_ECKEN =
    'in vec4 a; uniform mat4 uM; out vec2 t; out float wy;' + LF +
    'void main(){ vec4 P=uM*vec4(a.xy,0.,1.); t=a.zw; wy=P.y; gl_Position=vec4(P.x/960.,-P.y/540.,0.,(2400.-P.z)/2400.); }';

  SH_FUNKEN_ECKEN =
    'in vec2 a; in vec4 i; in vec4 c; in vec4 t; out vec2 q; out vec4 f; out float art;' + LF +
    'void main(){ q=a*2.-1.; f=c; art=t.x; float s=sin(t.y),k=cos(t.y); vec2 P=i.xy+vec2(q.x*k-q.y*s,q.x*s+q.y*k)*i.w; gl_Position=vec4(P.x/960.,-P.y/540.,0.,(2400.-i.z)/2400.); }';

  SH_TEILE =
    HILFEN + LF +
    'in vec2 p; in float wy; out vec4 o;' + LF +
    'uniform vec2 uG,uAufl; uniform float uR,uA,uSpiegel,uBoden;' + LF +
    'float rr(vec2 q,vec2 g,float r){ vec2 k=abs(q)-g*.5+r; return length(max(k,0.))+min(max(k.x,k.y),0.)-r; }' + LF +
    // Spiegelung im Boden: wird nach unten hin schnell schwächer
    'float sp(){ return uSpiegel>0. ? uSpiegel*exp(-max(wy-uBoden,0.)/115.) : 1.; }';

  SH_GRUND =
    'uniform sampler2D uT; uniform float uZeit,uHell,uLod,uZoom,uLicht; uniform vec2 uVers; uniform vec4 uUV;' + LF +
    'void main(){ vec2 u=(p/uG)/uZoom+.5+uVers; u=mix(uUV.xy,uUV.zw,u); vec3 c=vec3(0.);' + LF +
    ' if(uLod>.1){ float e=exp2(uLod)*.8; for(int i=0;i<12;i++){ float w=float(i)*2.4,r=sqrt((float(i)+.5)/12.); c+=textureLod(uT,u+vec2(cos(w),sin(w))*r*e/vec2(1920.,1080.),uLod-1.).rgb; } c/=12.; } else c=texture(uT,u).rgb;' + LF +
    ' float s=sin(u.x*17.+u.y*5.+uZeit*.55)*sin(u.x*7.-u.y*3.-uZeit*.37); c*=uHell*(1.+uLicht*s);' + LF +
    ' c+=(fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233)))*43758.5453)-.5)/255.; o=vec4(c,1.); }';

  SH_GLAS =
    'uniform sampler2D uT; uniform float uFase,uLod,uBrech,uHell,uDeck,uGlanz,uSchein,uKante; uniform vec3 uTon; uniform vec2 uVers;' + LF +
    'vec3 hol(vec2 u){ vec3 c=vec3(0.); float e=exp2(uLod)*.9; for(int i=0;i<10;i++){ float w=float(i)*2.4,r=sqrt((float(i)+.5)/10.); c+=textureLod(uT,u+vec2(cos(w),sin(w))*r*e/uAufl,max(uLod-1.,0.)).rgb; } return c/10.; }' + LF +
    'void main(){ float d=rr(p,uG,uR), aa=max(fwidth(d),.6); float al=st(aa*.5,-aa*.5,d); if(al<=0.) discard;' + LF +
    ' vec2 g=normalize(vec2(rr(p+vec2(1.,0.),uG,uR)-rr(p-vec2(1.,0.),uG,uR),rr(p+vec2(0.,1.),uG,uR)-rr(p-vec2(0.,1.),uG,uR))+1e-5);' + LF +
    ' float t=clamp(-d/uFase,0.,1.), m=pow(1.-t,1.8); vec2 u=(gl_FragCoord.xy-uVers)/uAufl, v=vec2(-g.x,g.y)*m*uBrech/vec2(1920.,1080.);' + LF +
    ' vec3 c=vec3(hol(u+v).r,hol(u+v*1.07).g,hol(u+v*1.14).b)*uHell;' + LF +
    ' c=mix(c,uTon,uDeck); float h=p.y/uG.y+.5; c+=uTon*uGlanz*pow(max(1.-h,0.),2.2)*.55;' + LF +
    ' float l=dot(g,normalize(vec2(-.45,-.9))), li=max(l,0.), sc=max(-l,0.);' + LF +
    ' c+=m*(li*.20-sc*.05); float k=st(2.4*aa,0.,abs(-d-1.4*aa)); c+=k*uKante*(.16+.95*li*li*li+.5*sc*sc*sc);' + LF +
    ' float k2=st(3.*aa,0.,abs(-d-uFase*.92)); c+=k2*uKante*.07*(li+sc);' + LF +
    ' float b=(p.x+p.y*.55)/uG.x; c+=exp(-qu((b-uSchein)*5.))*.17; float a=al*uA*sp(); o=vec4(c*a,a); }';

  SH_SCHATTEN =
    'uniform float uWeich,uPlus; uniform vec3 uTon;' + LF +
    'void main(){ float d=rr(p,uG,uR), a=1.-st(-uWeich,uWeich,d); a=(uPlus>.5? exp(-max(d,0.)/uWeich*3.2)*st(uWeich,uWeich*.55,d) : a*a)*uA*sp(); o=vec4(uTon*a,a*(1.-uPlus)); }';

  SH_BILD =
    'uniform sampler2D uT; uniform float uLicht,uSchein,uKante; uniform vec3 uTon; uniform vec4 uUV; uniform float uVorm;' + LF +
    'void main(){ vec4 c=texture(uT,mix(uUV.xy,uUV.zw,p/uG+.5)); if(uVorm>.5) c.rgb*=c.a; float d=rr(p,uG,uR), aa=max(fwidth(d),.6), al=uR>0.?st(aa*.5,-aa*.5,d):1.;' + LF +
    ' c.rgb*=uTon*uLicht; if(uR>0.){ vec2 q=p/uG; float b=q.x+q.y*.5; c.rgb+=exp(-qu((b-uSchein)*3.6))*.20*c.a; float k=st(2.6*aa,0.,abs(-d-1.4*aa)); c.rgb+=k*uKante*(.25+.6*max(-q.y*1.6-q.x*.6,0.)); }' + LF +
    ' o=c*al*uA*sp(); }';

  SH_ROEHRE =
    'uniform sampler2D uT; uniform float uVon,uBis,uGold,uZeit,uWelle,uFern,uDeck; uniform vec3 uTon,uHellTon; uniform vec2 uVers;' + LF +
    'void main(){ float hh=uG.y*.5, r=min(hh,uG.x*.5); vec2 k=max(abs(p)-uG*.5+r,vec2(0.)); float d=length(k)-r, aa=max(fwidth(d),.6); float al=st(aa*.5,-aa*.5,d);' + LF +
    ' float ny=clamp(p.y/hh,-1.,1.); vec2 u=(gl_FragCoord.xy-uVers)/uAufl; vec3 b=textureLod(uT,u+vec2(0.,ny*ny*ny*26./1080.),2.2).rgb;' + LF +
    ' vec3 c=b*.62+vec3(.10,.115,.14); if(uGold>.5) c=b*.45+vec3(.42,.27,.03)*(1.1-.5*abs(ny));' + LF +
    ' float ri=r*.76, x=p.x+uG.x*.5, xa=uVon+ri, xb=max(uBis-ri,xa); float df=length(vec2(x-clamp(x,xa,xb),max(abs(p.y)-hh+r,0.)))-ri; float f=uBis-uVon>2.?st(aa*.5,-aa*.5,df):0.;' + LF +
    ' float hy=p.y/(hh*.76); vec3 v=mix(uTon*.62,uTon*1.12,st(1.,-.7,hy)); v=mix(v,uHellTon,.72*exp(-qu((hy+.42)*2.9))); v+=uTon*.35*exp(-hy*hy*7.);' + LF +
    ' v*=1.+.13*sin(x*.055-uZeit*7.)*sin(x*.021+uZeit*3.);' + LF +
    ' if(uGold>.5){ float g=.5+.5*sin(x*.03-uZeit*3.); v=mix(vec3(1.,.55,.02),vec3(1.,.86,.28),st(.9,-.8,hy)); v=mix(v,vec3(1.,.98,.82),.8*exp(-qu((hy+.42)*2.8))+.35*pow(g,8.)); }' + LF +
    ' if(uDeck<0.){ float q=al*f*uA; o=vec4((v+uWelle*(.45+.9*(1.-ny*ny))*uHellTon)*q,q); return; }' + LF +
    ' c=mix(c,v,f); c+=exp(-qu((ny+.66)*6.5))*(.42+.25*uGold)*st(0.,r*.9,uG.x*.5-abs(p.x)+4.); c+=exp(-qu((ny-.82)*8.))*.12;' + LF +
    ' float e=st(2.2*aa,0.,abs(-d-1.2*aa)); c+=e*(.20+.35*max(-ny,0.)+.3*uGold); c+=uWelle*(.45+.9*(1.-ny*ny))*mix(uHellTon,vec3(1.),.35);' + LF +
    ' float a=al*uA; o=vec4(c*a,a); }';

  SH_SCHRIFT =
    'in vec2 t; in float wy; out vec4 o; uniform sampler2D uT; uniform float uA,uSpiegel,uBoden; uniform vec3 uTon;' + LF +
    'void main(){ float s=uSpiegel>0. ? uSpiegel*exp(-max(wy-uBoden,0.)/115.) : 1.; float c=texture(uT,t).r*uA*s; o=vec4(uTon*c,c); }';

  SH_FUNKEN =
    HILFEN + LF +
    'in vec2 q; in vec4 f; in float art; out vec4 o;' + LF +
    'void main(){ float r=length(q); float a=exp(-r*r*7.); if(art>.5){ vec2 k=abs(q); float s=max(0.,1.-r); a=exp(-r*r*34.)*1.3+s*s*(.035/(k.x+.022)*exp(-k.y*3.4)+.035/(k.y+.022)*exp(-k.x*3.4))*.55; } a*=st(1.,.72,r)*f.a; o=vec4(mix(f.rgb,vec3(1.),exp(-r*r*30.)*.85)*a,0.); }';

implementation

end.
