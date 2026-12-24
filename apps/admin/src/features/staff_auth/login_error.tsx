import { Message } from "@/components/message";
import { AppError, toAppError } from "@/lib/backend";
import { errorMessage } from "@/lib/error_message";
import { en } from "@/text/en";
import { loginProblem } from "./api";

export function LoginError({ error }: { error: unknown }) {
  const problem = loginProblem(error);
  return (
    <Message kind="error">
      {problem === "offline"
        ? errorMessage(new AppError(problem))
        : problem === "unexpected"
          ? errorMessage(toAppError(error))
        : en.login.errors[problem]}
    </Message>
  );
}
