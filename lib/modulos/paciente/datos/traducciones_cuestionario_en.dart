import 'package:flutter/widgets.dart';

import 'package:boom/nucleo/idioma/traducciones_psicobloom.dart';

/// Traducciones al ingles del catalogo de preguntas, contextos, notas
/// explicativas y opciones multiples del cuestionario de orientacion.
///
/// Las claves internas de respuesta ("Sí", "No" y nombres canonicos de
/// opciones) se conservan intactas para preservar compatibilidad con el
/// controlador y el analisis de orientacion.
class TraduccionesCuestionarioOrientacion {
  const TraduccionesCuestionarioOrientacion._();

  static String contexto(BuildContext context, String? textoEs) {
    final limpio = (textoEs ?? '').trim();
    if (limpio.isEmpty) return '';
    final en = _contextosEn[limpio];
    if (en == null) return limpio;
    return context.tr(limpio, en);
  }

  static String pregunta(BuildContext context, String id, String textoEs) {
    final en = _preguntasEn[id];
    if (en == null) return textoEs;
    return context.tr(textoEs, en);
  }

  static String explicacion(BuildContext context, String id, String textoEs) {
    final en = _explicacionesEn[id];
    if (en == null) return textoEs;
    return context.tr(textoEs, en);
  }

  static String opcion(BuildContext context, String opcionEs) {
    final en = _opcionesEn[opcionEs];
    if (en == null) return opcionEs;
    return context.tr(opcionEs, en);
  }

  static const Map<String, String> _contextosEn = <String, String>{
    'En los últimos 3 meses...': 'In the past 3 months...',
    'Historia personal': 'Personal history',
  };

  static const Map<String, String> _preguntasEn = <String, String>{
    // Etapa 2: Estado de ánimo
    'EA_01': 'Has there been a period when nothing felt enjoyable and you simply lost interest in things?',
    'EA_02': 'Has there been a period when even small everyday tasks made you feel very tired?',
    'EA_03':
        'Has there been a period when you felt very sad, depressed, or down?',
    'EA_04': 'Has there been a period when you got annoyed or irritated easily, or were in a bad mood so often that even small things made you angry?',
    'EA_05': 'Has there been a time when you seriously thought about ending your life?',
    'EA_06': 'Has there been a period when you felt so restless that you had to pace or move around constantly?',
    'EA_07': 'Has there been a period when you talked too much or much faster than usual?',
    'EA_08': 'Has there been a period when you thought you had special abilities or powers that made you stronger, smarter, or better than most people?',
    'EA_09': 'Has there been a period when you often felt your mind racing too quickly from one thought to another?',
    'EA_10': 'Has there been a period when you felt so euphoric, excited, on top of the world, or hyperactive that it got you into trouble or others thought you were not yourself?',

    // Etapa 3: Ansiedad
    'AN_01': 'Has it been hard for you to stop worrying?',
    'AN_02': 'Has worrying kept you from doing your work, taking care of household tasks, or getting along with others?',
    'AN_03': 'Are you someone who tends to feel very tense or has a hard time relaxing?',
    'AN_04': 'Have you often felt very nervous or uncomfortable around a group of people (for example, at a lunch or a party)?',
    'AN_05': 'Have you often avoided social situations because they made you nervous?',
    'AN_06': 'Have you felt compelled to count things over and over, or force yourself to do certain actions a specific number of times?',
    'AN_07': 'Has there been a period when you washed your hands or body repeatedly, or changed clothes many times a day because you felt they were dirty?',
    'AN_08': 'Have you often felt the need to check things over and over? For example, checking that the front door is locked, the stove is off, or that you finished something even when you know you already did?',
    'AN_09': 'Have unwanted thoughts, urges, or images come to your mind repeatedly that you could not get rid of?',
    'AN_10': 'Have you spent a lot of time each day doing things like counting, checking, or washing repeatedly—say, up to an hour or more?',
    'AN_11': 'Have you wished you could stop doing things like counting, checking, or washing over and over?',
    'AN_12': 'Have you experienced any of the following sensations, sometimes suddenly?',

    // Etapa 4: Experiencias traumáticas
    'ET_01': 'Have you ever experienced or witnessed an unusually frightening, horrifying, or traumatic event?',
    'ET_02': 'Have you had frequent nightmares or trouble sleeping because of what happened?',
    'ET_03': 'Have you tried very hard not to think about what happened and to avoid hearing or talking about it?',
    'ET_04': 'Have you avoided places, people, or activities that remind you of what happened?',
    'ET_05': 'Have you felt very upset, scared, or sad when something reminded you of what happened?',
    'ET_06': 'Have you had distressing thoughts or images of what happened when you did not want them to come to mind?',
    'ET_07': 'Have you felt unable to experience emotions, or felt detached from people, activities, or your surroundings?',
    'ET_08': 'Have you held strong negative beliefs about yourself, others, or the world because of what happened?',
    'ET_09': 'Have you frequently felt on guard, watchful, or easily startled?',

    // Etapa 5: Atención
    'AT_01': 'Most of the time, has it been hard to focus on what you are doing, especially when something is boring or other things are happening around you?',
    'AT_02': 'Have you often forgotten what you needed to do or what you had planned?',
    'AT_03': 'Have you often tried to avoid tasks that require sustained attention for a long period?',
    'AT_04': 'Have you made many careless mistakes because it is hard to focus carefully on details?',
    'AT_05': 'Have you often felt physically restless, as if you always had to keep moving or doing something, or found it hard to stay seated for long?',

    // Etapa 6: Inquietudes sobre la comida
    'IC_01':
        'Has anyone been worried because they thought you looked too thin?',
    'IC_02': 'Have you often felt badly about yourself because you thought you were overweight?',
    'IC_03': 'Have there been periods when you thought about food or eating almost all the time?',
    'IC_04': 'Do you avoid certain or many foods out of fear or negative experiences with food, rather than trying to lose weight?',
    'IC_05': 'Have you done any of the following to control your weight or body shape: making yourself vomit, using diuretics or laxatives, exercising excessively, or fasting?',
    'IC_06':
        'In the past 3 months, have you had a binge-eating episode like this?',

    // Etapa 7: Cambios de percepción
    'CP_01': 'Have you ever heard someone\'s voice speaking that other people could not hear?',
    'CP_02': 'Have you ever felt that someone was playing tricks on your mind?',
    'CP_03': 'Has a familiar place or environment ever seemed unreal to you?',
    'CP_04': 'Have you ever seen things that other people could not see or did not seem to see?',

    // Etapa 8: Alcohol y otras sustancias
    'AS_01': 'Have you drunk alcohol?',
    'AS_02': 'Has drinking alcohol caused problems for you at school or work?',
    'AS_03': 'Have you had arguments with your family or friends because of alcohol?',
    'AS_04': 'Have there been times when you drank more alcohol or for longer than you intended?',
    'AS_05': 'Have you used marijuana/cannabis in any form?',
    'AS_06': 'Has using marijuana caused problems for you at school or work?',
    'AS_07': 'Have you had arguments with your family or friends because of marijuana?',
    'AS_08': 'Have there been times when you used more marijuana or for longer than you intended?',
    'AS_09': 'Have you used any of the following substances to experience their intoxicating effects?',

    // Etapa 9: Otras adicciones
    'OA_01': 'Have you been concerned about excessive use of or dependence on any of the following activities?',
    'OA_02': 'Have any of these behaviors caused problems for you at school or work?',
    'OA_03': 'Have you had arguments with your family or friends because of any of these behaviors?',
    'OA_04': 'Have there been times when you engaged in any of these behaviors more or for longer than you intended?',
  };

  static const Map<String, String> _explicacionesEn = <String, String>{
    'EA_05': 'Note: Priority support question. If you are going through a crisis, remember that immediate, confidential professional support is available.',
    'AN_12': 'Examples: racing heart, shortness of breath, sweating, dizziness or trembling, sense of imminent danger or sudden terror.',
    'ET_01': 'For example, being seriously hurt or witnessing someone else being seriously hurt.',
    'ET_08': 'For example: "It was my fault. I can\'t trust anyone. The world is dangerous."',
    'IC_06': 'A binge means eating an amount of food most people would consider unusually large while feeling a loss of control.',
    'AS_09': 'Select all that apply or "None of the above".',
    'OA_01': 'Select all that apply.',
  };

  static const Map<String, String> _opcionesEn = <String, String>{
    'Heroína': 'Heroin',
    'Opiatos (oxicodona, fentanilo, Percocet, codeína, etc.)':
        'Opioids (oxycodone, fentanyl, Percocet, codeine, etc.)',
    'Psicodélicos o alucinógenos (LSD, psilocibina/hongos, ketamina, etc.)': 'Psychedelics or hallucinogens (LSD, psilocybin/mushrooms, ketamine, etc.)',
    'Estimulantes o anfetaminas (Adderall, Ritalin, met, etc.)':
        'Stimulants or amphetamines (Adderall, Ritalin, meth, etc.)',
    'Cocaína o crack': 'Cocaine or crack',
    'Sedantes (Xanax, Valium, Rohypnol, etc.)':
        'Sedatives (Xanax, Valium, Rohypnol, etc.)',
    'Éxtasis, molly o MDMA': 'Ecstasy, molly, or MDMA',
    'Inhalantes (pegamento, disolvente, gasolina, etc.)':
        'Inhalants (glue, solvents, gasoline, etc.)',
    'Jarabe para la tos con DXM': 'Cough syrup with DXM',
    'Ninguna de las anteriores': 'None of the above',
    'Autolesiones (cortarse, quemarse, golpearse, etc.)':
        'Self-harm (cutting, burning, hitting oneself, etc.)',
    'Videojuegos': 'Video games',
    'Internet (redes sociales, videos, scroll compulsivo, etc.)':
        'Internet (social media, videos, compulsive scrolling, etc.)',
    'Alimentación (comida chatarra, atracones, etc.)':
        'Eating (junk food, binge eating, etc.)',
    'Sexo o preocupaciones relacionadas': 'Sex or related concerns',
    'Compras compulsivas': 'Compulsive shopping',
    'El juego / apuestas': 'Gambling / betting',
    'Otros hábitos repetitivos': 'Other repetitive habits',
  };
}
