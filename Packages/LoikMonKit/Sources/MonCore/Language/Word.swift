import Foundation

/// The words on the screen. Their texts are in `Resources/words.json`, in English, Burmese and Mon. A test checks that
/// both lists agree.
public enum Word: String, CaseIterable, Sendable {
    case about, aboutTime, actualSize, addExplained, addPageNumbers, addPicture, addPictureHint, againAsk
    case againButton, againGo, againTurn, againWhy, allChecked, allCheckedState, allPages, already, asText, author
    case back, badLong, badMissing, badRepeats, blankPage, blockBad, blockEmpty, blockFailed, blockLoading
    case blockMemory, blockReading, blockReplaced, blockWaiting, bold, bookLanguage, bookTitle, burmese, busy
    case canStart, cancel, chapter, chapterHere, chapterInside, chapterOutside, chapterPut, chapterRemove, chapters
    case chaptersCount, chaptersEmpty, chaptersFind, chaptersFinding, chaptersHint, chaptersMissing
    case chaptersMissingHint, chaptersNone, chaptersRemoveAll, checkExplained, choose, clearAsk, clearBlocks
    case clearWhy, cleared, close, copied, copyText, cover, coverChange, coverFirst, coverNone, coverOwn, coverPick
    case coverType, credits, cutMargins, cutMarginsHint, degrees, delete, deleteAsk, deleteWhy, diskProblem
    case documentName, documents, drawBlock, drawHint, dropFiles, dropNow, earlier, english, epubHint, exportAll
    case exportButton, exportChecked, exportExplained, exportThis, exportTitle, exported, failedDamagedModel
    case failedMark, failedMemory, failedNoModel, failedOther, failedPage, fileDamaged, filePassword, fileProblem
    case fileType, find, findButton, findHint, findTitle, fitWidth, font, fontNoMon, fontNotInside, fontsOfApp
    case fontsOfMac, fontsOther, format, found, foundNone, freeHint, general, goOn, heading, help, hero, home, hours
    case italic, joinPrevious, keyJoin, keyPage, keySplit, keyStyle, kinds, language, largerText, later, loading
    case lookingForPictures, making, markDone, markHint, minutes, modelAutomatic, modelBack, modelBackWhy
    case modelDamaged, modelDiskFull, modelDownload, modelDownloading, modelInstalled, modelLook, modelLooking
    case modelNeeded, modelNeededWhy, modelNeedsApp, modelNewest, modelNone, modelOffline, modelPreparing
    case modelServer, modelTitle, modelUpdate, modelUpdateButton, modelUpdateWhy, mon, moreFiles, morePage, moveDown
    case moveUp, needsLook, newPages, next, nextPage, noDocuments, noText, notReadYet, `open`, optional, original
    case page, pageList, pageNumbers, pages, pagesExplained, paragraph, pause, pausedLine, pausing, pdfHint
    case pickHint, picture, pictureRemoved, pictures, picturesMissing, placing, plainText, previousPage, privacy
    case rangeBad, rangeHint, rangeNone, readMark, readPicture, readingLine, redo, removeBlock, removeBlockHint
    case removeFile, removeFileAsk, removeFileWhy, removeParagraph, removed, rename, replaceAll, replaceWith
    case replaced, replacedNone, restore, restoreAsk, restoreGo, restoreWhy, reveal, save, saved, saving
    case selectDocument, settings, setupTitle, shortcuts, showBlocks, skipPictures, smallerText, somePages, start
    case stateCheck, stateFailed, stateNew, statePaused, stateReading, stateWaiting, stepAdd, stepCheck, stepExport
    case stepPages, textHint, textOnly, textPanel, textSize, themeColor, themeOwn, themeUsual, timeLeft, toEditor
    case toRead, tryAgain, turn, typeHere, underOneMinute, undo, undoIt, unknown, unmark, unsaved, version
    case waitingAgain, waitingDraw, waitingLine, waitingPage, warnCheck, warnWaiting, welcomeExplained, whichPages
    case withPictures, wordHint, year, yearHint, yearWrong, zoomIn, zoomOut
}
