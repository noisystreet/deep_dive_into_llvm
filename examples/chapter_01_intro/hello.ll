; ============================================================
; 一个简单的 LLVM IR 程序
; 使用 lli 直接运行：
;   lli hello.ll
; 或用 llc 编译为机器码：
;   llc hello.ll -o hello.s
; ============================================================

; 声明外部函数 printf
declare i32 @printf(ptr, ...)

; 定义全局字符串常量
@format = private unnamed_addr constant [13 x i8] c"Hello, LLVM\0A\00"

; 定义 main 函数
define i32 @main() {
entry:
  ; 调用 printf
  %call = call i32 (ptr, ...) @printf(ptr noundef getelementptr inbounds ([13 x i8], ptr @format, i64 0, i64 0))
  ret i32 0
}
