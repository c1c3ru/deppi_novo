import Quill from 'quill';

import { protegerExportacaoQuill } from './quill-seguro';

describe('protegerExportacaoQuill', () => {
  const ATAQUE = 'https://x.com/"><img src=x onerror=alert(1)>';
  let katexOriginal: unknown;

  beforeAll(() => {
    katexOriginal = (window as any).katex;
    (window as any).katex = { render: () => undefined };
    protegerExportacaoQuill(Quill);
    protegerExportacaoQuill(Quill); // os dois formulários chamam a função
  });

  afterAll(() => {
    (window as any).katex = katexOriginal;
  });

  function exportar(formato: string, valor: string): HTMLElement {
    const editor = new Quill(document.createElement('div'));
    editor.insertEmbed(0, formato, valor);
    const saida = document.createElement('template');
    saida.innerHTML = editor.getSemanticHTML();
    return saida.content as unknown as HTMLElement;
  }

  it('não deixa a URL do vídeo virar tag no HTML exportado', () => {
    const saida = exportar('video', ATAQUE);
    expect(saida.querySelector('img')).toBeNull();
    expect(saida.querySelector('a')?.getAttribute('href')).toBe(ATAQUE);
  });

  it('não deixa a fórmula virar tag no HTML exportado', () => {
    const saida = exportar('formula', '<img src=x onerror=alert(1)>');
    expect(saida.querySelector('img')).toBeNull();
    expect(saida.textContent).toContain('<img src=x onerror=alert(1)>');
  });

  it('mantém o link de um vídeo normal', () => {
    const url = 'https://www.youtube.com/embed/abc?a=1&b=2';
    expect(
      exportar('video', url).querySelector('a')?.getAttribute('href')
    ).toBe(url);
  });
});
