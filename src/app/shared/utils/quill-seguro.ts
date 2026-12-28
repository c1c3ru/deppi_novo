// O Quill 2.0.x monta o HTML exportado de vídeo e fórmula sem escapar o valor
// (CVE-2025-15056), então um texto malicioso vira tag de verdade no
// `getSemanticHTML()`, que é o que o ngx-quill grava no formulário. Não existe
// versão corrigida: a 2.0.3 é a última, e a 2.0.2 tem exatamente o mesmo
// código. Por isso trocamos os dois formatos por versões que escapam o valor.
//
// Pode ser removido quando o Quill publicar uma versão com a correção.
const ENTIDADES: Record<string, string> = {
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
};

function escapar(valor: unknown): string {
  return String(valor ?? '').replace(/[&<>"']/g, (c) => ENTIDADES[c]);
}

const jaProtegidos = new WeakSet<object>();

// Chamar logo após carregar o Quill, antes de criar qualquer editor.
export function protegerExportacaoQuill(Quill: any): void {
  if (typeof Quill?.register !== 'function' || jaProtegidos.has(Quill)) return;

  const Video = Quill.import('formats/video');
  const Formula = Quill.import('formats/formula');

  class VideoSeguro extends Video {
    html(): string {
      const url = escapar(this['value']().video);
      return `<a href="${url}">${url}</a>`;
    }
  }

  class FormulaSegura extends Formula {
    html(): string {
      return `<span>${escapar(this['value']().formula)}</span>`;
    }
  }

  Quill.register(
    { 'formats/video': VideoSeguro, 'formats/formula': FormulaSegura },
    true
  );
  jaProtegidos.add(Quill);
}
