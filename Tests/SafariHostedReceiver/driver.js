"use strict";
(async () => {
  const id = document.body.dataset.provider;
  const mode = document.body.dataset.mode;
  const assert = (ok, message) => { if (!ok) throw new Error(message); };
  const eq = (a, b, code) => assert(JSON.stringify(a) === JSON.stringify(b), code);
  const receipt = {provider:id,mode,status:'FAIL',stage:'initialize',counts:null,
    features:{navigation:Boolean(window.navigation?.currentEntry), dataTransfer:typeof DataTransfer==='function',
      showPicker:typeof HTMLInputElement.prototype.showPicker==='function', imageBitmap:typeof createImageBitmap==='function',
      secureContext:window.isSecureContext},browser:navigator.userAgent};
  try {
    // None of these calls travel via Apple Events. The exact checked-in
    // production receiver is evaluated inside a single owned browser world.
    const ready = Date.now() + 12000;
    while (document.visibilityState !== 'visible' && Date.now()<ready) await new Promise(r=>setTimeout(r,50));
    assert(document.visibilityState === 'visible','not-visible');
    installFixture(mode);
    const app = 'com.apple.Safari';
    const native = {applicationID:app,sessionID:'fixture-only',windowID:'1',tabID:'2'};
    const profile = {id,adapterID:id+'-web',origins:[location.origin],routes:['/draft']};
    function send(body) { return program(body,native,profile); }
    function open() {
      const clickWitnessID = crypto.randomUUID();
      const state = send({action:'pinTarget',clickWitnessID,address:location.href});
      if(state!=='bound') throw new Error('pin-not-bound');
      return send({action:'captureTarget',clickWitnessID});
    }
    async function prepare(target,color) {
      const chunkBase64=fixture.png(color).split(',')[1];
      const b=Uint8Array.from(atob(chunkBase64),x=>x.charCodeAt(0));
      const hash=[...new Uint8Array(await crypto.subtle.digest('SHA-256',b))].map(v=>v.toString(16).padStart(2,'0')).join('');
      const identity={target,operationID:crypto.randomUUID(),assetID:crypto.randomUUID(),attempt:1,assetSHA256:hash};
      const op={target,identity,invocationID:crypto.randomUUID()};
      eq(send({...op,action:'begin',uploadName:'riftlet-'+identity.operationID+'.png',mediaType:'image/png',byteCount:b.length}).nextChunk,0,'begin');
      eq(send({...op,action:'chunk',chunkIndex:0,chunkBase64}).nextChunk,1,'chunk');
      return op;
    }
    async function settle(op) {
      let o=(await send({...op,action:'commit',chunkIndex:1})).observation;
      for(let i=0;i<55&&o.state!=='uploadStarted';i++) {
        await new Promise(r=>setTimeout(r,30));
        o=(await send({...op,action:'observe'})).observation;
      }
      assert(o.state==='uploadStarted' && o.exactImageIdentity && o.uploadStart.inputCount===1 && o.attachmentID,'receipt-not-exact:'+o.state);
      return o;
    }
    receipt.stage='pin';
    const target=open();
    receipt.stage='prepare';
    const op=await prepare(target,'red');
    if(mode==='routeRoundTrip'){
      receipt.stage='route';
      const original=location.href;
      history.pushState(null,'','?mode='+mode+'&draft=other');
      history.replaceState(null,'',original);
      const o=(await send({...op,action:'commit',chunkIndex:1})).observation;
      assert(o.preInputRetirement.inputSideEffectEntered===false,'retired-after-input');
      eq(o.preInputRetirement.reason,'targetInvalidBeforeInput','retire-reason');
      eq(fixture.counts.setter,0,'retired-setter');
    } else {
      receipt.stage='first-commit';
      const first=await settle(op);
      let repeatRejected=false;
      try{await send({...op,action:'commit',chunkIndex:1});}catch(e){repeatRejected=String(e).includes('COMMIT_REFUSED');}
      assert(repeatRejected,'repeat-commit');
      receipt.stage='second-commit';
      const next=open();
      eq(next.logicalDraftIdentity,target.logicalDraftIdentity,'changed-draft-binding');
      assert(next.clickBindingID!==target.clickBindingID,'old-click-binding');
      const second=await settle(await prepare(next,'blue'));
      assert(first.attachmentID!==second.attachmentID,'same-receipt');
    }
    receipt.stage='preservation';
    const out=fixture.snapshot(), n=mode==='routeRoundTrip'?0:2;
    eq(out.counts,{setter:n,input:n,change:n,send:0,submit:0,avatar:0},'side-effects');
    eq(out.old,'prior.png','prior-attachment');
    eq(out.text,fixture.before.text,'draft-text');
    eq(out.selection,fixture.before.selection,'draft-selection');
    receipt.status='PASS';receipt.stage='complete';
  } catch (e) {
    receipt.error=String(e).slice(0,220);
  } finally {
    receipt.counts=window.fixture?.snapshot().counts??null;
    await fetch('/result', {method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(receipt)});
  }
})();
