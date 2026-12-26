import {
  collection,
  getDocs,
  query,
  type DocumentData,
  type QueryConstraint,
} from "firebase/firestore/lite";
import { toAppError } from "./backend";
import { firebase } from "./firebase";

/** Others work on the same list, so it is never reused for long. */
export const FRESH = { staleTime: 15_000, refetchOnWindowFocus: true } as const;

/** Turns every error into one that `errorMessage` can explain. */
export async function read<Result>(work: () => Promise<Result>): Promise<Result> {
  try {
    return await work();
  } catch (error) {
    throw toAppError(error);
  }
}

export const readList = <Item>(
  path: string,
  toItem: (id: string, data: DocumentData) => Item,
  ...constraints: QueryConstraint[]
): Promise<Item[]> =>
  read(async () => {
    const { docs } = await getDocs(query(collection(firebase().db, path), ...constraints));
    return docs.map((item) => toItem(item.id, item.data()));
  });

export const toDate = (value: unknown): Date | null =>
  typeof value === "object" && value !== null && "toDate" in value ? (value as { toDate(): Date }).toDate() : null;
