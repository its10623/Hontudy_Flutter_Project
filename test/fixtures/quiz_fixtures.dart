import 'package:hontudy/domain/models/quiz.dart';

const testChoices = [
  'SYN → ACK → FIN',
  'SYN → SYN-ACK → ACK',
  'ACK → SYN → SYN-ACK',
  'FIN → ACK → SYN',
];

Map<String, dynamic> quizJson({
  Object? isExhausted = false,
  Object? widgetType = 'short_answer_input',
  Object? main = '네트워크',
  Object? topic = 'TCP',
  Object? subtopic = '3-way handshake',
  Object? questionText = 'TCP 연결을 맺을 때 주고받는 패킷 순서를 설명해 주세요.',
  Object? difficulty = '중',
  Object? referenceAnswer = 'SYN, SYN-ACK, ACK 순서로 주고받아요.',
  Object? choices,
  Object? correctIndex,
  Object? widgetContent,
  Object? codeSnippet,
}) {
  return {
    'is_exhausted': isExhausted,
    'widget_type': widgetType,
    'category': {'main': main, 'topic': topic, 'subtopic': subtopic},
    'question_text': questionText,
    'difficulty': difficulty,
    'reference_answer': referenceAnswer,
    'choices': choices,
    'correct_index': correctIndex,
    'widget_content': widgetContent,
    'code_snippet': codeSnippet,
  };
}

Map<String, dynamic> singleChoiceJson({
  Object? choices = testChoices,
  Object? correctIndex = 1,
  Object? widgetContent,
}) {
  return quizJson(
    widgetType: 'single_choice_question',
    referenceAnswer: null,
    choices: choices,
    correctIndex: correctIndex,
    widgetContent: widgetContent,
  );
}

Map<String, dynamic> feedbackJson({
  Object? isCorrect = true,
  Object? isOffTopic = false,
  Object? feedbackText = '맞아요. 세 번 주고받으며 양쪽의 시퀀스 번호를 확인해요.',
  Object? keyPoint = 'SYN → SYN-ACK → ACK',
  Object? imagePrompt,
  Object? codeBlock,
}) {
  return {
    'is_correct': isCorrect,
    'is_off_topic': isOffTopic,
    'feedback_text': feedbackText,
    'key_point': keyPoint,
    'image_prompt': imagePrompt,
    'code_block': codeBlock,
  };
}

Quiz testQuiz() {
  return const Quiz(
    qid: 'quiz-1',
    questionText: 'TCP 연결을 맺을 때 주고받는 패킷 순서를 설명해 주세요.',
    category: Category(
      main: '네트워크',
      topic: 'TCP',
      subTopic: '3-way handshake',
    ),
    difficulty: '중',
    referenceAnswer: 'SYN, SYN-ACK, ACK 순서로 주고받아요.',
    quizContent: QuizContent.shortAnswer(),
  );
}
