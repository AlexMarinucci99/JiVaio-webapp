// React renders the illustration at build time. The SVG plays on its own.
import React from "react";
import {renderToStaticMarkup} from "react-dom/server";
import {writeFileSync} from "node:fs";

const ink="#123866", sky="#e4f3ff";
function House({x,y,w,h,wall,roof="#e78858"}) {
  return <g transform={`translate(${x} ${y})`}>
    <path d={`M0 0h${w}v${h}H0z`} fill={wall}/>
    <path d={`M0 0h${w*.22}v${h}H0z`} fill="#244784" opacity=".14"/>
    <path d={`M-4 0l8 -11h${w-9}l9 11z`} fill={roof}/>
    {Array.from({length:Math.floor(h/16)},(_,j)=>
      <g key={j} fill="#42618a">{[.3,.55,.8].map(t=>
        <rect key={t} x={w*t-2} y={7+j*16} width="4" height="8" rx="1"/>)}</g>)}
  </g>
}
function Tree({x,y,s=1,dark=false}) {
  return <g transform={`translate(${x} ${y}) scale(${s})`}>
    <path d="M0 0v-26" stroke={ink} strokeWidth="4"/>
    <path d="M0 -12C-22 -12 -8 -72 0 -75C8 -72 22 -12 0 -12" fill={dark?"#07576a":"#14978b"}/>
    <path d="M0 -12C-22 -12 -8 -72 0 -75Z" fill="#062c5f" opacity=".22"/>
  </g>
}
function Basilica(){
  return <g transform="translate(321 174)">
    <path fill="#9c605c" d="M-82 40L0 0V118H-82Z"/>
    <path fill="#c68e79" d="M-82 50L0 21V118H-82Z"/>
    <path fill="url(#blocks)" d="M0 0H147V117H0Z"/>
    <path d="M0 6H147M0 25H147M0 67H147M0 112H147" stroke="#fff9e7" strokeWidth="4"/>
    <path stroke="#b65e55" strokeWidth="5" d="M-3 0H150"/>
    {[24,74,123].map((x,i)=><g key={x}>
      <g transform={`translate(${x} ${i===1?41:53}) scale(${i===1?1:.53})`}>
        <circle r="20" fill="#a34d4c" stroke="#fffcf2" strokeWidth="4"/>
        <circle r="15" fill={ink} stroke="#fff1d2" strokeWidth="2"/>
        {Array.from({length:12},(_,i)=><path key={i} d="M0 0V-15" transform={`rotate(${i*30})`} stroke="#fff1d2" strokeWidth="1.6"/>)}
        <circle r="4" fill="#fff1d2"/>
      </g>
      <g transform={`translate(${x} 116) scale(${i===1?1:.73})`}>
        <path d="M-16 0V-29a16 16 0 0 1 32 0V0" fill="#bd645b" stroke="#fff7df" strokeWidth="5"/>
        <path d="M-10 0V-26a10 10 0 0 1 20 0V0" fill={ink} stroke="#ffe2c9" strokeWidth="3"/>
      </g>
    </g>)}
  </g>
}
function Bus(){
  return <g className="bus">
    <ellipse cx="371" cy="359" rx="145" ry="7" fill="#11355d" opacity=".22"/>
    <path fill="#fdfcf7" d="M243 344v-65q0-12 12-12h224q15 0 18 12l12 43v22z"/>
    <rect x="272" y="261" width="79" height="6" rx="3" fill="#7697b7"/>
    <path fill="#1156ca" d="M243 313h263l4 15v20H243z"/>
    <path fill="#163a6a" d="M243 339h267v9H243z"/>
    <path fill="#75deca" d="M243 313h172l-70 20H243z"/>
    <path fill="#132f54" d="M248 277h241l11 34H248z"/>
    {[252,288,324,360,396].map(x=><rect key={x} x={x} y="281" width="31" height="26" rx="2" fill="#416889"/>)}
    <path d="M255 307l18-26h9l-18 26m66 0 18-26h16l-18 26m105 0 18-26h11l-18 26" fill="#77aac9"/>
    <rect x="428" y="276" width="35" height="69" fill="#142e55"/>
    {[431,447].map(x=><rect key={x} x={x} y="281" width="13" height="52" rx="2" fill="#436d92"/>)}
    <path d="M469 287h23l9 23h-32z" fill="#64a3ca"/>
    <path stroke="#ffca64" strokeWidth="3" d="M470 281h16"/>
    <path stroke={ink} strokeWidth="3" d="M493 283h12v10"/>
    <rect x="499" y="328" width="10" height="5" rx="2" fill="#ffdb6b"/>
    <rect x="243" y="319" width="5" height="9" fill="#fe753b"/>
    {[292,399,479].map(x=><g key={x} transform={`translate(${x} 346)`}>
      <circle r="15" fill="#0c2442"/><circle r="8" fill="#bad5eb"/><circle r="4" fill="#54769f"/>
    </g>)}
  </g>
}
function Scene(){
 return <svg xmlns="http://www.w3.org/2000/svg" width="720" height="390" viewBox="0 0 720 390">
  <style>{`
    @media(prefers-reduced-motion:no-preference){
      .bus{animation:arrive 2.6s cubic-bezier(.22,.74,.26,1) both}
      .cloud{animation:drift 4.8s ease-out both}
      @keyframes arrive{from{transform:translateX(-210px)}to{transform:translateX(32px)}}
      @keyframes drift{from{transform:translateX(-32px)}to{transform:translateX(0)}}
    }`}</style>
  <defs>
   <pattern id="blocks" width="16" height="16" patternUnits="userSpaceOnUse"><rect width="16" height="16" fill="#fff1da"/><path d="M0 8L8 0L16 8L8 16Z" fill="#e99c88"/></pattern>
   <linearGradient id="fade"><stop stopColor={sky}/><stop offset="1" stopColor={sky} stopOpacity="0"/></linearGradient>
  </defs>
  <circle fill="#ffbf4a" cx="523" cy="102" r="61"/>
  <g className="cloud" fill="white"><path d="M107 94q4-14 26-14q21-43 54-9q28-6 39 23Z"/><path d="M547 68q5-13 25-13q18-35 47-8q30-1 35 21Z"/></g>
  <path fill="#a3d4ef" d="M0 221L145 140L197 159L322 49L346 61L383 23L405 39L422 35L453 81L480 95L489 113L516 122L580 165L665 108L720 143V320H0Z"/>
  <path fill="#fff" d="M206 151L322 49L346 61L383 23L405 39L422 35L453 81L480 95L489 113L441 89L420 64L410 78L382 48L357 94L364 62L321 100L329 71L290 101L290 91Z"/>
  <path fill="#6ba6d5" d="M0 255L100 201L182 186L270 125L314 118L339 100L352 115L381 85L408 114L437 101L524 158L569 143L625 161L720 112V315H0Z"/>
  <path fill="#4485b8" d="M0 272Q110 208 216 216L296 170L340 153L384 165L436 141L510 173L640 130L720 170V305H0Z"/>
  <path fill="#3ba49e" d="M0 266Q160 191 331 218T720 145V310H0Z"/>
  {[120,170,215,257,479,511,551,594,638,680].map((x,i)=><House key={x} x={x} y={218-i%4*11} w={52} h={82+i%4*11} wall={["#ffe9bd","#ffd6b5","#fff6de"][i%3]}/>)}
  <g fill="#ffebbc"><rect x="532" y="148" width="30" height="100"/><path fill="#d55b46" d="M528 149l19-36 19 36z"/><path fill={ink} d="M540 172v-9a7 7 0 0 1 14 0v9Z"/></g>
  <Basilica/>
  {[130,154,225,249,483,503,600,632,699].map((x,i)=><Tree key={x} x={x} y={295} s={.68+i%3*.37} dark={i%2===0}/>)}
  <path fill="#097975" d="M0 310Q142 257 325 294T720 234V336H0Z"/>
  <path fill="#122f58" d="M0 330Q180 271 369 309T720 272V346H0Z"/>
  <path fill="#6294b9" d="M0 334H720V390H0Z"/>
  <path d="M0 375H720" stroke="#e9f8ff" strokeWidth="4" strokeDasharray="46 33"/>
  <path d="M583 334v-91" stroke={ink} strokeWidth="6"/>
  <rect x="564" y="216" width="38" height="43" rx="8" fill="#1156ca" stroke="#fff" strokeWidth="3"/>
  <rect x="572" y="224" width="22" height="24" rx="5" fill="#fff"/>
  <path stroke={ink} strokeWidth="3" d="M576 230h14v6h-14zM576 243h3m8 0h3"/>
  <Bus/>
  <rect width="215" height="390" fill="url(#fade)"/>
 </svg>
}
writeFileSync(new URL("../../web/aquila.svg",import.meta.url),renderToStaticMarkup(<Scene/>));
