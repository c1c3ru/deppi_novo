import { RevistaArtigo, RevistaEdicao } from '../../shared/models';

/** Nome oficial da publicação, usado em cabeçalhos e na citação. */
export const ANAIS_TITULO =
  'Anais da Mostra Científica do IFCE Campus Maracanaú';

/**
 * Dados institucionais aprovados pela Comissão (protótipo "Modelo para
 * implementação pela TI"). Trocar o ISSN só depois da atribuição oficial.
 */
export const ANAIS_INFO = {
  periodicidade: 'Anual',
  formato: 'Eletrônico',
  acesso: 'Aberto',
  idioma: 'Português',
  issn: 'A solicitar',
  contato: 'deppi.maracanau@ifce.edu.br',
  endereco: 'Avenida Vice-Presidente José Alencar, s/n, Bairro Jereissati I, Maracanaú – CE, CEP 61939-140, Brasil',
  telefone: '(85) 3512-8733',
  telefoneHref: 'tel:+558535128733',
  site: 'https://portal.ifce.edu.br/campus/maracanau/',
  coordenacao: 'Luis José Silveira de Sousa',
  revisao: [
    'Cícero José Sousa da Silva',
    'Luiz Carlos Silveira de Sousa',
    'Stenisia Denis Holanda Lavor Gurgel',
  ],
  afiliacaoPadrao: 'Instituto Federal de Educação, Ciência e Tecnologia do Ceará (IFCE) — Campus Maracanaú',
  afiliacaoKalleu: 'Universidade Federal do Ceará (UFC) — doutorando',
  comissao: [
    'Adriana Gonçalves de Sales Costa',
    'Francisco de Assis Francelino Alves',
    'Francisco Jucivanio Felix de Sousa',
    'Heloisa Beatriz Cordeiro Moreira',
    'Juliana de Brito Marques do Nascimento',
    'Kalleu Fernando de Alencar Carvalho',
    'Keyla de Souza Lima Cruz',
    'Luiz Carlos Silveira de Sousa',
    'Maria do Socorro Ribeiro Hortegal Filha',
  ],
} as const;

/**
 * O banco não tem um campo próprio para o PDF do trabalho. Quando quem edita
 * insere no conteúdo um link para um arquivo .pdf, ele vira o botão "PDF".
 */
export function extrairLinkPdf(
  content: string | null | undefined
): string | null {
  if (!content) return null;
  const regex = /href\s*=\s*["']([^"']+?\.pdf(?:[?#][^"']*)?)["']/i;
  const match = regex.exec(content);
  if (!match) return null;
  const url = match[1].trim();
  // Só aceita http(s) ou caminhos do próprio site (ex.: /uploads/...).
  return /^(https?:\/\/|\/)/i.test(url) ? url : null;
}

/** Texto em minúsculas e sem acentos, para a busca não depender de grafia. */
export function normalizarTexto(texto: string | null | undefined): string {
  return (texto ?? '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
}

export function filtrarTrabalhos(
  artigos: RevistaArtigo[],
  termo: string
): RevistaArtigo[] {
  const busca = normalizarTexto(termo).trim();
  if (!busca) return artigos;
  return artigos.filter((a) =>
    [a.title, a.authors, a.summary].some((campo) =>
      normalizarTexto(campo).includes(busca)
    )
  );
}

const GRAU_PARENTESCO = /^(?:filho|neto|sobrinho|j[uú]nior|jr\.?)$/i;

function todoEmMaiusculas(texto: string): boolean {
  return /\p{Lu}/u.test(texto) && !/\p{Ll}/u.test(texto);
}

/** "Venceslau Lima Filho" → "LIMA FILHO, Venceslau". */
function inverterNome(nome: string): string {
  const partes = nome.split(' ');
  if (partes.length < 2) return nome.toUpperCase();
  const comParentesco =
    partes.length > 2 && GRAU_PARENTESCO.test(partes[partes.length - 1]);
  const sobrenome = partes.splice(comParentesco ? -2 : -1).join(' ');
  return `${sobrenome.toUpperCase()}, ${partes.join(' ')}`;
}

/**
 * Autores no formato da citação ("SOBRENOME, Nome; SOBRENOME, Nome"). O campo
 * é texto livre e o cadastro mistura "SOBRENOME, Nome; ..." com
 * "Nome Sobrenome; ..." e "Nome Sobrenome, Nome Sobrenome". Por isso a vírgula
 * ora separa o sobrenome do nome, ora separa dois autores.
 */
export function formatarAutoresCitacao(
  autores: string | null | undefined
): string {
  const texto = (autores ?? '').replace(/\s+/g, ' ');
  const separadoPorPontoEVirgula = texto.includes(';');
  const nomes: string[] = [];

  for (const trecho of texto.split(';')) {
    const partes = trecho
      .split(',')
      .map((p) => p.trim())
      .filter(Boolean);
    // Uma única vírgula entre ";" ou depois de uma só palavra: "Medeiros, Daniel".
    const parUnico =
      partes.length === 2 &&
      (separadoPorPontoEVirgula || !partes[0].includes(' '));

    for (let i = 0; i < partes.length; i++) {
      const atual = partes[i];
      const proxima = partes[i + 1];
      const sobrenomeENome =
        proxima !== undefined &&
        (parUnico || (todoEmMaiusculas(atual) && !todoEmMaiusculas(proxima)));
      if (sobrenomeENome) {
        nomes.push(`${atual.toUpperCase()}, ${proxima}`);
        i++;
      } else {
        nomes.push(inverterNome(atual));
      }
    }
  }
  return nomes.join('; ');
}

/** Sugestão de citação no formato usado pelos anais de evento (ABNT simplificada). */
export function sugestaoDeCitacao(
  artigo: RevistaArtigo,
  edicao: RevistaEdicao | null | undefined
): string {
  const autores = formatarAutoresCitacao(artigo.authors);
  const volume = edicao ? `, v. ${edicao.volume}` : '';
  const ano = edicao ? `, ${edicao.ano}` : '';
  const prefixo = autores ? `${autores}. ` : '';
  return `${prefixo}${artigo.title}. In: ${ANAIS_TITULO}${volume}. Maracanaú: IFCE${ano}.`;
}

/**
 * Link aceito para o edital da edição, com o mesmo critério do backend: PDF
 * enviado pelo próprio site (/uploads/...) ou endereço http(s).
 */
export const EDITAL_URL_PATTERN =
  /^(https?:\/\/\S+|\/uploads\/(?!.*\.\.)\S+)$/i;

/** Identificação oficial das edições, sem alterar o título armazenado no banco. */
export function nomeMostraCientifica(ano: number): string | null {
  if (ano === 2025) return 'I Mostra Científica';
  if (ano === 2026) return 'II Mostra Científica';
  return null;
}

/** Afiliação institucional do corpo editorial. */
export function afiliacaoEditorial(nome: string): string {
  return nome === 'Kalleu Fernando de Alencar Carvalho'
    ? ANAIS_INFO.afiliacaoKalleu
    : ANAIS_INFO.afiliacaoPadrao;
}
