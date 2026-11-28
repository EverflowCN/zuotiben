#import "@preview/exam-zh-next:0.1.0": *
#show: exam.with(title: [Everflow 数学练习], subject: [数学])
#make-title()
= 选择题
#question[
  已知 $f(x)=x^2$，则 $f'(1)=$ #paren[B]
  #choices(answer: "B")[1][2][3][4]
]
= 填空题
#question[
  $integral_0^1 x dif x =$ #fillin[$1/2$]。
]
= 解答题
#problem(points: 10)[
  求函数 $f(x)=x^2$ 的导数。
  #solution[$f'(x)=2x$。#score(10)]
]
