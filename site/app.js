// Mostra PLN 2026.2: filtros por modalidade, busca e carrossel das miniaturas.
// Sem JavaScript, todos os cartões aparecem e os controles ficam ocultos.
(function () {
  'use strict';
  document.documentElement.classList.add('js');

  var itens = Array.prototype.slice.call(document.querySelectorAll('.grade > li'));
  var botoes = Array.prototype.slice.call(document.querySelectorAll('.filtro'));
  var campo = document.getElementById('busca');
  var contagem = document.getElementById('contagem');
  var vazio = document.getElementById('vazio');
  var limpar = document.getElementById('limpar');
  var modo = 'todos';

  function normaliza(s) {
    return (s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '');
  }

  function atualiza() {
    var q = normaliza(campo ? campo.value.trim() : '');
    var porModo = { todos: 0, webapp: 0, poster: 0, repo: 0 };
    var visiveis = 0;
    itens.forEach(function (li) {
      var casa = !q || normaliza(li.getAttribute('data-busca')).indexOf(q) !== -1;
      var m = li.getAttribute('data-modo');
      if (casa) { porModo.todos += 1; porModo[m] += 1; }
      var mostra = casa && (modo === 'todos' || m === modo);
      li.hidden = !mostra;
      if (mostra) visiveis += 1;
    });
    botoes.forEach(function (b) {
      var id = b.getAttribute('data-modo');
      b.setAttribute('aria-pressed', id === modo ? 'true' : 'false');
      var n = b.querySelector('.n');
      if (n) n.textContent = '(' + porModo[id] + ')';
    });
    if (contagem) {
      contagem.textContent = visiveis === 0 ? 'Nenhum projeto' : visiveis === 1 ? '1 projeto' : visiveis + ' projetos';
    }
    if (vazio) vazio.hidden = visiveis !== 0;
  }

  botoes.forEach(function (b) {
    b.addEventListener('click', function () { modo = b.getAttribute('data-modo'); atualiza(); });
  });
  if (campo) campo.addEventListener('input', atualiza);
  if (limpar) limpar.addEventListener('click', function () {
    modo = 'todos';
    if (campo) campo.value = '';
    atualiza();
    if (campo) campo.focus();
  });
  atualiza();

  // Carrossel: troca a cada 5 s, pausa com o ponteiro ou o foco no cartão; respeita movimento reduzido.
  var reduz = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var carrosseis = Array.prototype.slice.call(document.querySelectorAll('.thumb[data-multi]')).map(function (thumb) {
    var imgs = Array.prototype.slice.call(thumb.querySelectorAll('img'));
    var pontos = Array.prototype.slice.call(thumb.querySelectorAll('.ponto'));
    var card = thumb.closest('.card');
    var c = { atual: 0, pausado: false };
    c.ir = function (k) {
      c.atual = (k + imgs.length) % imgs.length;
      imgs.forEach(function (im, i) {
        im.classList.toggle('ativa', i === c.atual);
        im.setAttribute('aria-hidden', i === c.atual ? 'false' : 'true');
      });
      pontos.forEach(function (p, i) { p.setAttribute('aria-pressed', i === c.atual ? 'true' : 'false'); });
    };
    pontos.forEach(function (p, i) { p.addEventListener('click', function () { c.ir(i); }); });
    ['mouseenter', 'focusin'].forEach(function (ev) { card.addEventListener(ev, function () { c.pausado = true; }); });
    card.addEventListener('mouseleave', function () { c.pausado = card.contains(document.activeElement); });
    card.addEventListener('focusout', function (e) { if (!card.contains(e.relatedTarget)) c.pausado = false; });
    return c;
  });
  if (!reduz && carrosseis.length) {
    setInterval(function () {
      carrosseis.forEach(function (c) { if (!c.pausado) c.ir(c.atual + 1); });
    }, 5000);
  }
})();
