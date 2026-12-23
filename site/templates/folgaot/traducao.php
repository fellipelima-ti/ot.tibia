<?php
defined('MYAAC') or die('Direct access not allowed!');
/*
 * FolgaOt - traducao das paginas padrao do MyAAC (noticias, personagens, online, ranking, casas, guilds, equipe,
 * conta...). Aplicada no conteudo, no titulo e no rodape pelo template.php: cobre os textos do PHP e dos templates
 * Twig de uma vez e continua valendo quando o MyAAC e atualizado. Frases inteiras ou entre > e < (nunca palavras
 * soltas), para nao mexer em nomes de jogadores, noticias ou atributos do HTML.
 */

function folgaTraducoes(): array
{
	static $t = null;
	if ($t !== null) {
		return $t;
	}
	$palavras = [
		// titulos (trilha)
		'Latest News' => 'Últimas notícias', 'News Archive' => 'Arquivo de notícias', 'Changelog' => 'Mudanças',
		'Lost Account Interface' => 'Perdi minha conta', 'Who is online?' => 'Quem está online?', 'Highscores' => 'Ranking',
		'Last Kills' => 'Últimas mortes', 'Support in game' => 'Equipe do jogo', 'Experience Table' => 'Tabela de experiência',
		'Frequently Asked Questions' => 'Perguntas frequentes', 'Change Password' => 'Trocar senha', 'Change E-Mail' => 'Trocar email',
		'Change Info' => 'Meus dados', 'Create Character' => 'Criar personagem', 'Delete Character' => 'Apagar personagem',
		'Change Comment' => 'Editar perfil', 'Register Account' => 'Chave de recuperação', ' - Characters' => ' - Personagens',
		'>Characters<' => '>Personagens<', '>Houses<' => '>Casas<', '>Guilds<' => '>Guilds<',

		// noticias
		'» Comment on this news' => '» Comentar esta notícia', 'Comment on this news' => 'Comentar esta notícia',
		'Author:' => 'Autor:', '>News archive<' => '>Arquivo de notícias<', 'There are no news' => 'Ainda não há notícias',
		'MyAAC installed. (:' => 'Site do FolgaOt no ar!',
		'>Type<' => '>Tipo<', '>Where<' => '>Onde<', '>Date<' => '>Data<', '>Description<' => '>Descrição<',

		// rodape
		'Currently there is ' => 'Agora há ', ' visitors.' => ' visitantes no site.', ' visitor.' => ' visitante no site.',
		'Page has been viewed ' => 'Página vista ', ' times.' => ' vezes.', 'Load time: ' => 'Carregou em ',
		' seconds.' => ' segundos.', 'Powered by ' => 'Feito com ',

		// criar conta
		'To play on FolgaOt you need an account. All you have to do to create your new account is to enter an account name, password, country and your email address. Also you have to agree to the terms presented below. If you have done so, your account name will be shown on the following page and your account password will be sent to your email address along with further instructions. If you do not receive the email with your password, please check your spam filter.'
			=> 'Para jogar no FolgaOt você precisa de uma conta. Escolha o nome da conta, a senha, o país e o seu email, crie o primeiro personagem e aceite as regras. Depois enviamos um link para o seu email: abra o link para liberar a conta (se não chegar, olhe a pasta de spam).',
		'Create FolgaOt Account' => 'Criar conta no FolgaOt', 'Account Name:' => 'Nome da conta:', 'Email Address:' => 'Email:',
		'Please use a real address!' => 'Use um email de verdade!', 'We will send a link to validate your Email.' => 'Vamos enviar um link para confirmar o seu email.',
		'Country:' => 'País:', 'Repeat password:' => 'Repita a senha:', 'Password:' => 'Senha:', 'Character Name:' => 'Nome do personagem:',
		'Sex:' => 'Sexo:', 'Vocation:' => 'Vocação:', 'Please select the following check box:' => 'Marque a caixa abaixo:',
		'I agree to the ' => 'Eu aceito as ', 'FolgaOt Rules' => 'Regras do FolgaOt',
		'> male<' => '> masculino<', '> female<' => '> feminino<', '>male<' => '>masculino<', '>female<' => '>feminino<',

		// perdi minha conta
		'The Lost Account Interface can help you to get back your account name and password. Please enter your character name and select what you want to do.'
			=> 'Aqui você recupera o nome da conta e a senha. Digite o nome de um personagem da conta e escolha o que quer fazer.',
		'Please enter your character name' => 'Digite o nome do personagem', 'What do you want?' => 'O que você quer?',
		'Send me new password and my account name to account e-mail adress.' => 'Mandar uma senha nova e o nome da conta para o email da conta.',
		' I got <b>recovery key</b> and want set new password and e-mail adress to my account.' => ' Tenho a <b>chave de recuperação</b> e quero trocar a senha e o email.',
		'Account maker is not configured to send e-mails, you can\'t use Lost Account Interface. Contact with admin to get help.'
			=> 'O envio de emails do site ainda não está ligado. Fale com a equipe pelo Suporte.',

		// personagens
		'Here you can get detailed information about a certain player on FolgaOt.' => 'Procure um personagem do FolgaOt para ver os detalhes.',
		'Search Character' => 'Procurar personagem', 'Character Information' => 'Personagem', 'Name:' => 'Nome:',
		'Profession:' => 'Vocação:', 'Residence:' => 'Cidade:', 'House:' => 'Casa:', 'Last login:' => 'Último login:',
		'Created:' => 'Criado em:', 'Account Status:' => 'Conta:', 'Premium Account' => 'VIP', 'Free Account' => 'Grátis',
		'Never logged in.' => 'Nunca entrou.', 'Guild Membership:' => 'Guild:', ' of the ' => ' da ', 'Comment:' => 'Comentário:',
		'Former Names:' => 'Nomes antigos:', 'Married to:' => 'Casado com:', 'Achievement Points:' => 'Pontos de conquista:',
		'>Equipment<' => '>Equipamento<', 'Character Deaths' => 'Mortes', 'Killed at level ' => 'Morto no level ',
		' by field item' => ' por fogo/campo', '(soloed)' => '(sozinho)', ' and by ' => ' e por ', 'Character Frags' => 'Frags',
		'Signature' => 'Assinatura', 'Show links' => 'Mostrar links', 'Account Information' => 'Conta', '>Status<' => '>Situação<',
		'>Name<' => '>Nome<', '>Vocation<' => '>Vocação<', '>Outfit<' => '>Roupa<',
		'fist fighting' => 'punhos', 'club fighting' => 'clava', 'sword fighting' => 'espada',
		'axe fighting' => 'machado', 'distance fighting' => 'distância', 'shielding' => 'escudo', '>fishing<' => '>pesca<',
		'Character not found.' => 'Personagem não encontrado.', 'Character with this name doesn\'t exist.' => 'Não existe personagem com esse nome.',
		
		'>Hidden<' => '>Escondido<', 'This character has been deleted.' => 'Este personagem foi apagado.',

		// online
		'*Note: Online List is updated every 15 minutes.' => '*A lista de online atualiza a cada 15 minutos.',
		' - 1 - 6 Frags' => ' - 1 a 6 frags', ' - 6+ Frags or Red Skull' => ' - 6+ frags ou caveira vermelha',
		' - 10+ Frags or Black Skull' => ' - 10+ frags ou caveira preta', 'World Information' => 'Mundo', 'Status:' => 'Situação:',
		'Players Online:' => 'Jogadores online:', 'Location Datacenter:' => 'Servidor:', 'Server date & time:' => 'data e hora do servidor:',
		'PvP Type:' => 'Tipo de PvP:', 'Open PvP' => 'PvP aberto', 'Optional PvP' => 'PvP opcional', 'Hardcore PvP' => 'PvP hardcore',
		'Players Online' => 'Jogadores online', '>sort<' => '>ordenar<', '>Name&#160;&#160;' => '>Nome&#160;&#160;', '>Vocation&#160;&#160;' => '>Vocação&#160;&#160;', '>Level&#160;&#160;' => '>Level&#160;&#160;', 'Currently no one is playing on ' => 'Ninguém jogando agora no ',
		'Overall Maximum:' => 'Recorde:', ' players on ' => ' jogadores em ',

		// ranking
		'*Note: Highscores are updated every 15 minutes.' => '*O ranking atualiza a cada 15 minutos.', 'Ranking for ' => 'Ranking de ',
		' on FolgaOt' => ' no FolgaOt', '>Filters<' => '>Filtros<', 'Choose a Skill' => 'Escolha a skill', 'Choose a skill' => 'Escolha a skill',
		'Choose a vocation' => 'Escolha a vocação', '>Experience<' => '>Experiência<', '>Magic<' => '>Magic level<',
		'>Shielding<' => '>Escudo<', '>Distance<' => '>Distância<', '>Club<' => '>Clava<', '>Sword<' => '>Espada<', '>Axe<' => '>Machado<',
		'>Fist<' => '>Punhos<', '>Fishing<' => '>Pesca<', '>[ALL]<' => '>[TODAS]<', '>None<' => '>Sem vocação<', '>Rank<' => '>Posição<',
		'>Points<' => '>Pontos<', 'ranking for level' => 'ranking de level', 'level on FolgaOt' => 'level no FolgaOt',
		'No records yet.' => 'Ainda não há ninguém aqui.',

		// ultimas mortes
		' died at level ' => ' morreu no level ', 'No one died on ' => 'Ninguém morreu ainda no ',

		// casas
		'House Search' => 'Procurar casas',
		'Here you can see the list of all available houses, flats. Click on any view button to get more information about a house or adjust the search criteria and start a new search.'
			=> 'Lista de casas e flats. Clique em Ver para os detalhes de uma casa, ou mude os filtros e procure de novo.',
		'Every morning during global server save there is automatic house cleaning. Server delete house owners who have not logged in last days or have not paid house rent. Remember to leave money for a rent in depo in same city where you have house!'
			=> 'Casas de quem passa muito tempo sem entrar ou sem pagar o aluguel são liberadas no server save. Deixe o dinheiro do aluguel no banco.',
		'>Town<' => '>Cidade<', '>Order<' => '>Ordem<', '>all states<' => '>todas<', '>free<' => '>livres<', '>rented<' => '>alugadas<', '> all states' => '> todas', '> free' => '> livres', '> rented' => '> alugadas',
		'> by name' => '> por nome', '> by size' => '> por tamanho', '> by rent' => '> por aluguel', '> all<' => '> todas<', '> houses and flats' => '> casas e flats',
		'> guildhalls' => '> casas de guild', '>Size<' => '>Tamanho<', '>Rent<' => '>Aluguel<', '>Owner<' => '>Dono<', 'rented by ' => 'alugada por ',
		'No houses with specified criterias.' => 'Nenhuma casa com esses filtros.',
		'This house is currently free' => 'Esta casa está livre', 'The house has been rented by ' => 'A casa foi alugada por ',
		'Houses in ' => 'Casas em ', 'Status: free' => 'Situação: livre', 'Status: rented' => 'Situação: alugada',

		// guilds
		'Active Guilds on FolgaOt' => 'Guilds do FolgaOt', 'Create Guild' => 'Criar guild', 'Actually there is no guild on server.' => 'Ainda não há guilds.',
		'Before you can create a guild you must login.' => 'Entre na sua conta para criar uma guild.',
		'Guild Information' => 'Guild', 'Guild Members' => 'Membros', 'Invited Characters' => 'Convidados', 'No invited characters found.' => 'Ninguém convidado.',
		'Name and Title' => 'Nome e título', 'The guild was founded on ' => 'A guild foi fundada em ',
		'It is currently active.' => 'Está ativa.', 'Guild leader' => 'Líder',

		// equipe
		'>Last login<' => '>Último login<', '>Never.<' => '>Nunca.<', 'Never.' => 'Nunca.', '>God<' => '>Dono<',
		'>Gamemaster<' => '>Gamemaster<', '>Community Manager<' => '>Gerente da comunidade<', '>Senior Tutor<' => '>Tutor sênior<', '>Tutor<' => '>Tutor<',

		// tabela de experiencia
		'This is a list of the experience points that are required to advance to the various levels. Remember you can also check the respective skill bar in your skill window of the client to check your progress towards the next level.'
			=> 'Experiência que cada level pede. No jogo, a barra da janela de skills mostra quanto falta para o próximo.',
		'>Experience Table<' => '>Tabela de experiência<', '>Experience<' => '>Experiência<',

		// faq
		'Toggle all' => 'Abrir todas', 'What is this?' => 'O que é isto?',

		// conta: senha, email, dados, personagens
		'Please enter your current password and a new password. For your security, please enter the new password twice.'
			=> 'Digite a senha atual e a senha nova duas vezes.',
		'Current Password:' => 'Senha atual:', 'New Password:' => 'Senha nova:', 'New Password Again:' => 'Repita a senha nova:',
		'Your password has been changed.' => 'Sua senha foi trocada.',
		'Please enter your password and the new email address. Make sure that you enter a valid email address which you have access to.'
			=> 'Digite a sua senha e o email novo. Use um email que você consegue abrir.',
		'For security reasons, the actual change will be finalised after a waiting period of ' => 'Por segurança, a troca só termina depois de ',
		' days.' => ' dias.', 'Change Email Address' => 'Trocar email', 'New Email Address:' => 'Email novo:',
		'Here you can tell other players about yourself. This information will be displayed alongside the data of your characters. If you do not want to fill in a certain field, just leave it blank.'
			=> 'Conte aos outros jogadores sobre você. Aparece junto dos seus personagens. Pode deixar em branco o que não quiser mostrar.',
		'Change Public Information' => 'Dados públicos', 'Real Name:' => 'Nome:', 'Location:' => 'Cidade:',
		'Please choose a name, vocation and sex for your character.' => 'Escolha o nome, a vocação e o sexo do personagem.',
		'In any case the name must not violate the naming conventions stated in the FolgaOt Rules, or your character might get deleted or name locked.'
			=> 'O nome tem que seguir as Regras do FolgaOt; senão o personagem pode ser apagado ou ter o nome bloqueado.',
		'Please enter your character name.' => 'Digite o nome do personagem.', 'Select your vocation:' => 'Escolha a vocação:',
		'To delete a character enter the name of the character and your password.' => 'Para apagar um personagem, digite o nome dele e a sua senha.',
		'Here you can see and edit the information about your character.' => 'Aqui você edita o perfil do personagem.',
		'If you do not want to specify a certain field, just leave it blank.' => 'Pode deixar em branco o que não quiser mostrar.',
		'Edit Character Information' => 'Perfil do personagem', 'Hide Account:' => 'Esconder conta:',
		'check to hide your account information' => 'marque para esconder os dados da conta', '[max. length: 2000 chars, 50 lines (ENTERs)]' => '[até 2000 letras e 50 linhas]',
		'To generate recovery key for your account please enter your password.' => 'Para gerar a chave de recuperação, digite a sua senha.',
		'Generate recovery key' => 'Gerar chave de recuperação', 'Wrong password.' => 'Senha errada.',
		'Please enter your password!' => 'Digite a sua senha!',

		// botoes (value dos input e texto dos botoes de imagem)
		'value="Submit"' => 'value="Enviar"', 'value="Back"' => 'value="Voltar"', 'value="View"' => 'value="Ver"', 'value="Login"' => 'value="Entrar"',
		'value="Search"' => 'value="Procurar"', 'value="Edit"' => 'value="Editar"', 'value="Create Guild"' => 'value="Criar guild"',
		'>Submit<' => '>Enviar<', '>Back<' => '>Voltar<', '>View<' => '>Ver<', '>Search<' => '>Procurar<',
	];
	$t = $palavras;
	return $t;
}

function folgaTraduzir(string $html): string
{
	if ($html === '') {
		return $html;
	}
	// frases longas: no HTML do MyAAC elas tem quebras de linha e espacos duplos no meio
	static $longas = null;
	if ($longas === null) {
		$longas = [];
		foreach (folgaTraducoes() as $en => $pt) {
			if (strlen($en) > 40 && strpos($en, ' ') !== false) {
				$longas['/' . str_replace(' ', '\\s+', preg_quote($en, '/')) . '/'] = $pt;
			}
		}
	}
	foreach ($longas as $re => $pt) {
		$html = preg_replace($re, str_replace(['\\', '$'], ['\\\\', '\\$'], $pt), $html);
	}
	$html = strtr($html, folgaTraducoes());
	// "morreu no level 100 by Rotworm"
	$html = preg_replace('/((?:morreu|Morto) no level (?:<strong>)?\d+(?:<\/strong>)? )by /', '$1por ', $html);
	// fuso fixo "CEST" dos templates do MyAAC (o site usa o horario de Brasilia)
	$html = str_replace([' CEST<', ' CEST '], ['<', ' '], $html);
	// datas em ingles -> dd/mm/aaaa
	static $meses = ['Jan' => '01', 'Feb' => '02', 'Mar' => '03', 'Apr' => '04', 'May' => '05', 'Jun' => '06',
		'Jul' => '07', 'Aug' => '08', 'Sep' => '09', 'Oct' => '10', 'Nov' => '11', 'Dec' => '12'];
	static $longos = ['January' => '01', 'February' => '02', 'March' => '03', 'April' => '04', 'May' => '05', 'June' => '06',
		'July' => '07', 'August' => '08', 'September' => '09', 'October' => '10', 'November' => '11', 'December' => '12'];
	// data zerada (personagem/conta criados antes de o servidor guardar a data)
	$html = preg_replace('/\b(?:Dec 31 1969|Jan 01 1970), \d\d:\d\d:\d\d\b/', '—', $html);
	$html = preg_replace('/\b(?:31 December 1969|1 January 1970), \d{1,2}:\d\d [ap]m\b/', '—', $html);
	// "Dec 22 2026, 19:47:07"
	$html = preg_replace_callback('/\b(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) (\d{1,2}) (\d{4}), (\d\d:\d\d):\d\d\b/',
		fn($m) => sprintf('%02d/%s/%s %s', $m[2], $meses[$m[1]], $m[3], $m[4]), $html);
	// "21 Dec 2026, 22:28"
	$html = preg_replace_callback('/\b(\d{1,2}) (Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) (\d{4}), (\d{1,2}:\d\d)\b/',
		fn($m) => sprintf('%02d/%s/%s %s', $m[1], $meses[$m[2]], $m[3], $m[4]), $html);
	// "22 December 2026, 9:00 pm" e "22 December 2026"
	$html = preg_replace_callback('/\b(\d{1,2})(?:st|nd|rd|th)? (January|February|March|April|May|June|July|August|September|October|November|December) (\d{4})(?:,? (\d{1,2}):(\d\d)(?::\d\d)? ?([ap]m)?)?/',
		function ($m) use ($longos) {
			$d = sprintf('%02d/%s/%s', $m[1], $longos[$m[2]], $m[3]);
			if (!empty($m[4])) {
				$h = (int)$m[4];
				if (!empty($m[6])) {
					$h = ($h % 12) + ($m[6] === 'pm' ? 12 : 0);
				}
				$d .= sprintf(' %02d:%s', $h, $m[5]);
			}
			return $d;
		}, $html);
	// sexo na pagina do personagem ("Sexo:</td><td>male")
	$html = preg_replace('/(Sexo:<\/td>\s*<td[^>]*>)\s*male\s*</', '$1masculino<', $html);
	$html = preg_replace('/(Sexo:<\/td>\s*<td[^>]*>)\s*female\s*</', '$1feminino<', $html);
	return $html;
}
